extends Node2D

signal grip_closed

const GearArt = preload("res://scripts/assembly/GearArt.gd")
const ENAMEL = preload("res://assets/robot_enamel.gdshader")
const GAIT_SPEED := 170.0
var tracks := GearArt.new("tracks")
var engine := GearArt.new("twin")
var boost := preload("res://scripts/assembly/ExperimentalEngine.gd").new()
var vacuum := GearArt.new("vacuum")
var _paint := ShaderMaterial.new()
var swivel := preload("res://scripts/RobotSwivel.gd").new(_paint, false)
var _moving := false

@onready var player: AnimationPlayer = $AnimationPlayer
@onready var steam: CPUParticles2D = $Chassis/Chimney/SteamOutlet/BoilerSteam
@onready var head: Node2D = $Chassis/Head
@onready var chassis: Node2D = $Chassis
@onready var arm: Node2D = $Chassis/NearArm
@onready var far_arm: Node2D = $Chassis/FarArm
@onready var socket := far_arm.position
@onready var stack: Node2D = $Chassis/Chimney
@onready var shoulder := arm.position
@onready var stack_rest := stack.position
@onready var face: ShaderMaterial = $Chassis/Head/Dome.material
@onready var wrist: Node2D = $Chassis/FarArm/Wrist
@onready var held: Sprite2D = $Chassis/FarArm/Wrist/HeldFruit
@onready var glints: Node2D = $Glints

var _steam_burst: CPUParticles2D
var _idle_delay := 0.0
var _blink_in := 1.6
var _gaze := Vector2.RIGHT
var _focus := Vector2.ZERO
var _grasp := Vector2.ZERO
var _fruit_scale := Vector2.ONE
var _fruit_angle := 0.0
var _sparkle := 0.0
var _spinning := false
var _surging := false
var _turn := 0.0

func _ready() -> void:
	_paint.shader = ENAMEL
	$Chassis/Boiler.material = _paint
	swivel.position = Vector2(0, -246)
	swivel.scale = Vector2.ONE / scale.x
	chassis.add_child(swivel)
	chassis.move_child(swivel, far_arm.get_index())
	chassis.move_child(stack, far_arm.get_index())
	stack.show_behind_parent = true
	# The original Kettle rig uses full-resolution texture coordinates.
	for module in [tracks, engine, vacuum]:
		module.scale = Vector2.ONE / scale.x
		module.hide()
	tracks.position = Vector2(656, 1031)
	add_child(tracks)
	move_child(tracks, $Chassis.get_index())
	engine.position = Vector2(-48, -127)
	$Chassis/Chimney.add_child(engine)
	vacuum.position = $Chassis/FarArm.position
	$Chassis.add_child(vacuum)
	vacuum.visibility_changed.connect(func(): $Chassis/FarArm.visible = not vacuum.visible)
	glints.draw.connect(_draw_glints)
	_idle_delay = randf_range(2.5, 5.0)
	_steam_burst = steam.duplicate()
	_steam_burst.name = "SteamBurst"
	_steam_burst.emitting = false
	_steam_burst.one_shot = true
	_steam_burst.preprocess = 0.0
	_steam_burst.explosiveness = 0.68
	_steam_burst.amount = 8
	_steam_burst.lifetime = 0.85
	_steam_burst.scale_amount_min = 0.65
	_steam_burst.scale_amount_max = 1.12
	_steam_burst.initial_velocity_min = 43.0
	_steam_burst.initial_velocity_max = 66.0
	steam.get_parent().add_child(_steam_burst)

func configure(parts: Array, paint: Color) -> void:
	tracks.visible = "tracks" in parts
	$NearHip.visible = not tracks.visible
	$FarHip.visible = not tracks.visible
	boost.equip("experimental" in parts)
	engine.kind = "experimental" if boost.enabled else "twin"
	engine.visible = boost.enabled or "twin" in parts
	engine.queue_redraw()
	$Chassis/Chimney/Brass.visible = not engine.visible
	_paint.set_shader_parameter("enamel", paint)
	if player.current_animation != &"pickup":
		vacuum.visible = "vacuum" in parts

func _draw() -> void:
	draw_set_transform(Vector2(656, 1177), 0.0, Vector2(1.0, 0.13))
	draw_circle(Vector2.ZERO, 426.0, Color(0.18, 0.08, 0.0, 0.32), true, -1, true)

# Run just after AnimationPlayer poses the wrist on each physics tick.
func _physics_process(delta: float) -> void:
	var clip := player.current_animation
	var t := player.current_animation_position
	if vacuum.visible:
		vacuum.suction = smoothstep(0.12, 0.41, t) * (1.0 - smoothstep(0.78, 1.0, t)) if clip == &"pickup" else boost.power
	swivel.idle(delta, clip == &"idle" and not _moving and not boost.active, _moving and not boost.active)
	_moving = false
	_engine_pose(clip == &"pickup")
	var smile := 0.0
	var look := Vector2(0.8, 0.0)
	if held.visible and (clip != &"pickup" or t >= 0.98):
		held.hide()
		_sparkle = 0.0
		glints.queue_redraw()
	if clip == &"idle":
		# Look around between puffs, leading the swivel of the lid.
		var angle := t * TAU / player.current_animation_length
		look = Vector2(cos(angle), 0.4 * sin(angle))
		var weight := swivel.amount()
		if swivel.gesture == swivel.GREET:
			# A broad wind-up, two quick little waves and a happy squint.
			var wave := sin(swivel.progress * TAU * 3)
			arm.rotation += weight * (1.87 + 0.27 * wave)
			$Chassis/NearArm/Wrist.rotation += weight * 0.62 * wave
			head.rotation += weight * 0.14
			look = Vector2(-1, -0.4)
			smile = smoothstep(0.4, 0.76, weight)
		elif swivel.gesture == swivel.REST:
			head.rotation -= weight * 0.18
			$Chassis/Chimney.rotation += weight * 0.17
			look = Vector2(-0.85, -1)
			smile = smoothstep(0.4, 0.76, weight) * smoothstep(0.42, 0.5, swivel.progress)
	elif clip == &"walk" or clip == &"pickup":
		if held.visible:
			_raise_fruit(t)
			smile = smoothstep(0.67, 0.74, t) * (1.0 - smoothstep(0.9, 1.0, t))
		var point := held.global_position if held.visible else _focus
		look = (head.to_local(point) - Vector2(100, -130)).normalized()
	if _surging:
		look = Vector2(cos(boost.phase * TAU * 3), -0.8)
	_gaze = _gaze.lerp(look, 1.0 - exp(-delta * 18.0))
	_blink_in -= delta
	if _blink_in < -0.16:
		_blink_in = randf_range(2.2, 4.4)
	var blink := 1.0 - smoothstep(0.015, 0.08, absf(_blink_in + 0.08))
	_swivel_pose(blink)
	face.set_shader_parameter("gaze", _gaze)
	face.set_shader_parameter("blink", blink if clip != &"pickup" else 0.0)
	face.set_shader_parameter("smile", smile)

func _engine_pose(picking: bool) -> void:
	engine.charge = boost.charge
	var surge := boost.power > 0.0 and not picking
	if surge and not _surging:
		_steam_burst.restart()
	_surging = surge
	if not surge:
		return
	var wave := TAU * 4.0 * boost.phase
	var kick := boost.power
	head.rotation += (-0.13 + 0.09 * cos(wave)) * kick
	$Chassis/NearArm/Wrist.rotation += 0.62 * cos(wave) * kick
	if not vacuum.visible:
		chassis.rotation -= (0.21 + 0.04 * sin(wave)) * kick
		arm.rotation += (1.0 + 0.86 * sin(wave)) * kick
		far_arm.rotation -= (0.89 + 0.75 * cos(wave + 0.4)) * kick
		wrist.rotation -= 0.73 * sin(wave) * kick

func _swivel_pose(blink: float) -> void:
	var spin := _surging and vacuum.visible
	if spin or _spinning:
		glints.queue_redraw()
	_spinning = spin
	_turn = TAU * 3 * smoothstep(0.0, 1.0, boost.phase) if spin else swivel.idle_angle()
	if not swivel.visible and _turn == 0.0:
		return
	swivel.pose(_turn, blink, boost.power)
	for part in [head, $Chassis/FarShoulderBearing, $Chassis/DialEnamel, $Chassis/Needle]:
		part.visible = not swivel.visible
	if not swivel.visible:
		stack.position = stack_rest
		stack.show_behind_parent = true
		for limb in [arm, far_arm]:
			limb.transform = Transform2D(limb.rotation, shoulder if limb == arm else socket)
			limb.show_behind_parent = false
		vacuum.show_behind_parent = false
		vacuum.transform = Transform2D(0.0, Vector2.ONE / scale.x, 0.0, socket)
		vacuum.depth = 0.0
		return
	# All attachments travel around the same vertical shaft. Neither the
	# boiler's bottom band nor the legs inherit the turn.
	var depth := sin(_turn)
	var side := cos(_turn)
	var facing := 1.0 if side >= 0 else -1.0
	var reach := maxf(0.05, absf(side))
	stack.position = Vector2(stack_rest.x * side + 205 * depth, stack_rest.y - 65 * depth)
	stack.show_behind_parent = -depth - 0.66 * side < 0.0
	var intake := Vector2(socket.x * side, socket.y + 102 * depth)
	vacuum.transform = Transform2D(0.0, Vector2(facing, 1) / scale.x, 0.0, intake)
	vacuum.depth = depth
	vacuum.show_behind_parent = depth < 0
	var lift := 1.15 * boost.power if spin else 0.15 * swivel.amount()
	for limb in [arm, far_arm]:
		var origin := shoulder if limb == arm else socket
		var z := -depth if limb == arm else depth
		var angle := lift + 0.41 * z if limb == arm else -lift - 0.41 * z
		var at := Vector2(origin.x * side, origin.y + 100 * z)
		limb.transform = Transform2D(Vector2(facing * (0.6 + 0.4 * reach), 0), Vector2.DOWN, at) * Transform2D(angle, Vector2.ZERO)
		limb.show_behind_parent = z < 0

func watch_fruit(point: Vector2) -> void:
	_focus = point

func suck_in(sprite: Sprite2D, index: int, spinning := false) -> void:
	# Collection has committed. Fly a visual copy so the pickup can't be
	# collected twice or saved halfway down the hose.
	var fruit := Sprite2D.new()
	fruit.texture = sprite.texture
	fruit.modulate = sprite.modulate
	add_child(fruit)
	fruit.global_transform = sprite.global_transform
	sprite.hide()
	if index == 0:
		_steam_burst.restart()
	var start := fruit.global_position
	var initial := fruit.scale
	var pull := fruit.create_tween()
	if not spinning:
		pull.set_speed_scale(player.get_playing_speed())
		pull.tween_interval(index * 0.06)
	pull.tween_method(func(t: float):
		var arc := Vector2.UP * (26 + 9*index)
		if spinning:
			arc = Vector2(68 * cos(_turn), -52 + 20 * sin(_turn))
		fruit.global_position = start.lerp(vacuum.to_global(vacuum.mouth), t) + arc * sin(PI*t)
		fruit.rotation = t * PI * 1.7
		fruit.scale = initial * (1.0 - smoothstep(0.45, 1.0, t))
	, 0.0, 1.0, 0.39)
	pull.tween_callback(fruit.queue_free)

# The gameplay pickup is complete. Keep its appearance inside the articulated
# claw until the end of the lift, without keeping a second collectible alive.
func lift_fruit(sprite: Sprite2D) -> void:
	held.texture = sprite.texture
	held.modulate = sprite.modulate
	_grasp = wrist.to_local(sprite.global_position)
	_fruit_scale = sprite.global_scale
	_fruit_angle = sprite.global_rotation
	sprite.hide()
	held.show()
	_steam_burst.restart()
	_raise_fruit(player.current_animation_position)

func _raise_fruit(t: float) -> void:
	var release := smoothstep(0.78, 0.93, t)
	var lift := smoothstep(0.41, 0.68, t)
	# The fruit starts at its precise contact point, then settles in the palm.
	# Use world rotation to keep the stem upright when facing left.
	var palm := wrist.to_global(_grasp.lerp(Vector2(154, 156), lift))
	var point := palm + Vector2.UP * (5.0 * lift + 17.0 * release)
	var angle := lerp_angle(_fruit_angle, 0.0, lift)
	held.global_transform = Transform2D(angle, _fruit_scale * (1.0 - release), 0.0, point)
	_sparkle = smoothstep(0.59, 0.73, t) * (1.0 - smoothstep(0.82, 0.98, t))
	glints.queue_redraw()

func _draw_glints() -> void:
	if _spinning:
		glints.draw_set_transform(Vector2(656, 727), 0, Vector2.ONE / scale.x)
		for i in 3:
			var streak := PackedVector2Array()
			var radius := 97.0 + i * 12
			for j in 18:
				var a := _turn + i * TAU / 3.0 - j * 0.083
				streak.append(Vector2(radius * cos(a), radius * 0.21 * sin(a) - i * 12))
			glints.draw_polyline(streak, Color(0.1, 0.88, 1.0, 0.31 * boost.power), 6.0, true)
			glints.draw_polyline(streak, Color(0.95, 1, 0.81, 0.86 * boost.power), 2.0, true)
	if _sparkle <= 0.0:
		return
	for side in [-1, 1]:
		var center := to_local(held.global_position) + Vector2(side * 166, -121 + 67 * side)
		glints.draw_set_transform(center, 0, Vector2.ONE * _sparkle)
		glints.draw_colored_polygon(PackedVector2Array([Vector2(-69, 0), Vector2(-13, -14),
			Vector2(0, -91), Vector2(13, -14), Vector2(69, 0), Vector2(13, 14),
			Vector2(0, 91), Vector2(-13, 14)]), Color("#fff8aa"))

func idle(delta: float) -> void:
	if player.current_animation != &"idle":
		player.play(&"idle", 0.12)
		_idle_delay = randf_range(2.5, 5.0)
	_idle_delay -= delta
	if _idle_delay <= 0.0:
		_idle_delay = randf_range(3.0, 6.0)
		_steam_burst.restart()

func walk(distance: float, delta: float) -> void:
	_moving = true
	if tracks.visible:
		tracks.roll(distance)
		idle(0.0)
		return
	var rate := distance / (GAIT_SPEED * delta)
	if player.current_animation != &"walk" or not is_equal_approx(player.get_playing_speed(), rate):
		player.play(&"walk", 0.09, rate, rate < 0.0)

func pick_up(rate: float) -> void:
	player.play(&"pickup", 0.09, rate)

func miss() -> void:
	_blink_in = 0.08
	player.play(&"idle", 0.3)

# Called by the pickup clip on the frame the leading claw closes.
func close_grip() -> void:
	grip_closed.emit()
