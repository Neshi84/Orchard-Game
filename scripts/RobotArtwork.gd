extends Node2D

signal grip_closed

@onready var player: AnimationPlayer = $AnimationPlayer
@onready var steam: CPUParticles2D = $Chassis/Chimney/SteamOutlet/BoilerSteam
@onready var head: Node2D = $Chassis/Head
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

func _ready() -> void:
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

func _draw() -> void:
	draw_set_transform(Vector2(656, 1177), 0.0, Vector2(1.0, 0.13))
	draw_circle(Vector2.ZERO, 426.0, Color(0.18, 0.08, 0.0, 0.32), true, -1, true)

# Run just after AnimationPlayer poses the wrist on each physics tick.
func _physics_process(delta: float) -> void:
	var clip := player.current_animation
	var t := player.current_animation_position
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
	elif clip == &"walk" or clip == &"pickup":
		if held.visible:
			_raise_fruit(t)
			smile = smoothstep(0.67, 0.74, t) * (1.0 - smoothstep(0.9, 1.0, t))
		var point := held.global_position if held.visible else _focus
		look = (head.to_local(point) - Vector2(100, -130)).normalized()
	_gaze = _gaze.lerp(look, 1.0 - exp(-delta * 18.0))
	_blink_in -= delta
	if _blink_in < -0.16:
		_blink_in = randf_range(2.2, 4.4)
	var blink := 1.0 - smoothstep(0.015, 0.08, absf(_blink_in + 0.08))
	face.set_shader_parameter("gaze", _gaze)
	face.set_shader_parameter("blink", blink if clip != &"pickup" else 0.0)
	face.set_shader_parameter("smile", smile)

func watch_fruit(point: Vector2) -> void:
	_focus = point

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

func walk(rate: float) -> void:
	if player.current_animation != &"walk" or not is_equal_approx(player.get_playing_speed(), rate):
		player.play(&"walk", 0.09, rate, rate < 0.0)

func pick_up() -> void:
	player.play(&"pickup", 0.09)

func miss() -> void:
	_blink_in = 0.08
	player.play(&"idle", 0.3)

# Called by the pickup clip on the frame the leading claw closes.
func close_grip() -> void:
	grip_closed.emit()
