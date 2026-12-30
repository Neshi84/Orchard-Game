extends Node2D

signal idle_started(greeting: bool)
signal extending

## All pivots are in game pixels, facing right with the origin between the boots.
const PARTS := preload("res://assets/rivet.png")
const BOILER := Rect2(208, 12, 551, 484)
const Head = preload("res://scripts/robots/RivetHead.gd")
const RivetSkin = preload("res://scripts/robots/RivetSkin.gd")
const Wheels = preload("res://scripts/robots/RivetWheels.gd")
const HEAD := Head.HEAD
const STACK := Rect2(1468, 72, 240, 405)
const BOOT := Rect2(52, 508, 340, 286)
const GEAR := Rect2(440, 507, 300, 289)
const BASKET := Rect2(772, 509, 351, 286)
const TUBE := Rect2(1286, 590, 194, 132)
const CUFF := Rect2(1182, 568, 98, 176)
const REST := Vector2(90, -78)
const THROW := Vector2(80, -146)
const CATCH := Vector2(-62, -61)
const SHOULDER := Vector2(47, -82)
const ENGINE_MOUNT := Vector2(-50, -116)
# Body, bucket and boots. A reaching arm can extend beyond this rectangle.
const BODY_BOUNDS := Rect2(-130, -190, 260, 205)
const FRUIT_CENTER := Vector2(0, 5)
const INK := Color("#371408")
const GearArt = preload("res://scripts/assembly/GearArt.gd")
const Gear = preload("res://scripts/assembly/RobotGear.gd")
const GroundArms = preload("res://scripts/robots/GroundArms.gd")
const IdleGestures = preload("res://scripts/robots/IdleGestures.gd")
const ENAMEL = preload("res://assets/robot_enamel.gdshader")

var tracks := GearArt.new("tracks")
var wheels := false
var _wheel_angle := 0.0
var engine := GearArt.new("twin")
var boost := preload("res://scripts/assembly/ExperimentalEngine.gd").new()
var clamp_head := GearArt.new("shaker")
var has_bucket := false
var _wave := 0.0
var _travel := 0.0
var vacuum := GearArt.new("vacuum")
var fitting: Node2D
var shaker := false
var _surging := false
var working := false
var _kick := 0.0
var rate: float:
	get: return Gear.TWIN_SPEED if engine.visible and not boost.enabled else 1.0 + boost.power

## Physics tweens advance after _physics_process. Update the tool on the
## same frame as the shaft and fruit, including the fastest part of a lift.
var claw := REST:
	set(value):
		claw = value
		_pose_tool()
var grip := 0.0:
	set(value):
		grip = value
		_pose_tool()
var pressure := 0.0
var twist := 0.0:
	set(value):
		twist = value
		_pose_tool()
var sparkle := 0.0
var happy := false
var leaf := false
var _drift := 0.0
var _gaze := REST
var _time := 0.0
var _phase := 0.0
var _stride := 0.0
var _tuck := 0.0
var altitude := 0.0
var _blink_in := 2.0
var _body := Vector2.ZERO
var _basket := Vector2.ZERO
var _catch_position := Vector2.ZERO
var _extension := 0.0
# Capture the body's pose before physics tweens advance the tool and fruit.
# Only the final tick's drawing commands are needed for the rendered frame.
var _arm_end := REST
var _pose_pressure := 0.0
var _bucket_extension := 0.0
var _leaf_drift := -1.0
var _glint := 0.0
var _effect_position := Vector2.ZERO
var _bucket_size: Vector2:
	get: return Vector2(54, 44).lerp(Vector2(90, 54), _bucket_extension)
var _moving := false
var _nod := 0.0
var _nap := 0.0
var _idle_gaze := REST
var idle := IdleGestures.new()
var head := Head.new()
var skin: RivetSkin
var _pose_changed := true
var _had_foreground := false
var _shadow := Node2D.new()
var _stack := Node2D.new()
var _gauge := Node2D.new()

@onready var arms: GroundArms = $GroundArms
@onready var steam: CPUParticles2D = $Steam
@onready var foreground: Node2D = $Foreground

func _ready() -> void:
	# Draw after the camera and the last physics step of this frame.
	process_priority = 1
	foreground.draw.connect(_draw_foreground)
	material = ShaderMaterial.new()
	material.shader = ENAMEL
	head.position = Vector2(0,-125)
	add_child(head)
	move_child(head, $GroundArms.get_index())
	for module in [tracks, engine, clamp_head, vacuum]:
		module.hide()
		add_child(module)
		module.show_behind_parent = module == tracks or module == engine
	move_child(clamp_head, $HeldFruit.get_index())
	tracks.position = Vector2(0, -18)
	engine.position = ENGINE_MOUNT
	# Keep the fixed outlines in their original paint order. The shadow
	# sits over the tracks, the stack behind the boiler and the dial on top.
	_shadow.show_behind_parent = true
	_shadow.draw.connect(_draw_shadow)
	add_child(_shadow)
	_stack.show_behind_parent = true
	_stack.draw.connect(_draw_stack)
	add_child(_stack)
	_gauge.draw.connect(_draw_gauge)
	add_child(_gauge)
	move_child(_gauge, 0)

func mount(visual: Script, bucket: bool) -> void:
	has_bucket = bucket
	if fitting:
		fitting.hide()
		fitting.queue_free()
	fitting = null
	if visual:
		fitting = visual.new()
		add_child(fitting)
	clamp_head.visible = shaker
	arms.equip(not fitting and not shaker and not vacuum.visible, not has_bucket)
	if not working:
		claw = REST
		_gaze = REST
	_pose_tool()
	_prepare_pose()
	if get_tree().paused:
		_redraw_pose()

func configure(parts: Array, paint: Color, skin_id := Gear.ORIGINAL, drive_style := "tracks") -> void:
	shaker = "shaker" in parts
	vacuum.visible = "vacuum" in parts
	# Racer includes the artwork even when no travel upgrade is fitted.
	wheels = skin_id == "racer" or ("tracks" in parts and drive_style == "wheels")
	tracks.visible = "tracks" in parts and not wheels
	boost.equip("experimental" in parts)
	engine.kind = "experimental" if boost.enabled else "twin"
	engine.visible = boost.enabled or "twin" in parts
	material.set_shader_parameter("enamel", paint)
	_stack.visible = not engine.visible and skin_id == Gear.ORIGINAL
	queue_redraw()
	if head.skin_id == skin_id:
		return
	head.skin_id = skin_id
	steam.visible = skin_id == Gear.ORIGINAL or skin_id == "racer"
	if skin:
		skin.free()
		skin = null
	if skin_id != Gear.ORIGINAL:
		skin = RivetSkin.new(skin_id)
		add_child(skin)
	_redraw_pose()

func roll_drive(distance: float) -> void:
	if tracks.visible:
		tracks.roll(distance)
	elif wheels:
		_wheel_angle = fposmod(_wheel_angle + distance / Wheels.RADIUS, TAU)
		_pose_changed = true

func set_altitude(height: float) -> void:
	# Only the rig moves vertically. The shadow stays on the path beneath it.
	altitude = height
	position.y = -height
	_shadow.position.y = height
	_tuck = smoothstep(0.0, 46.0, height)
	var fade := smoothstep(0.0, 90.0, height)
	_shadow.scale = Vector2.ONE * (1.0 - 0.28 * fade)
	_shadow.modulate.a = 1.0 - 0.56 * fade

func walk(distance: float) -> void:
	_moving = true
	_travel = distance
	if tracks.visible or wheels:
		roll_drive(distance)
		return
	_stride = 1.0 - _tuck
	_phase += distance * _stride * TAU / (GroundArms.GAIT_SPEED * 0.4)

func _physics_process(delta: float) -> void:
	_time += delta
	arms.travel(0.0 if tracks.visible or wheels or _tuck > 0.4 else _travel / delta)
	_travel = 0.0
	_blink_in -= delta
	if _blink_in < -0.14:
		_blink_in = randf_range(2.4, 4.5)
		if pressure == 0.0 and not steam.emitting:
			steam.restart()
	_stride = maxf(0.0, _stride - delta * 6.0)
	var bob := absf(sin(_phase)) * _stride
	_body = Vector2(2.2 * cos(_phase) * _stride, sin(_time * 3.8) * 1.1 - 4.0 * bob + pressure * 2.0)
	if arms.player.current_animation == &"pickup":
		var t := arms.player.current_animation_position
		_body = arms.offset
		pressure = smoothstep(0, 0.39, t) * (1.0 - smoothstep(0.39, 0.8, t))
		if arms.held.visible:
			_gaze = to_local(arms.held.global_position)
			happy = t > 0.67 and t < 0.94
			sparkle = smoothstep(0.59, 0.73, t) * (1.0 - smoothstep(0.82, 0.98, t))
	_basket = _body + Vector2(-62 - 4 * sin(_phase) * _stride, -45 + 3.0 * bob)
	_wave = 0.0
	_engine_pose()
	_idle_pose(delta)
	arms.pose(_body, _wave, _kick, boost.phase)
	if _extension > 0:
		_basket = _basket.lerp(_catch_position, _extension)
		_basket.y += 9 * sin(PI * _extension)
	engine.position = _body + ENGINE_MOUNT
	if steam.visible:
		steam.position = _body + Vector2(-63, -128) if skin else engine.position + Vector2(-6, -20)
	_pose_tool()
	_prepare_pose()

func _prepare_pose() -> void:
	_pose_changed = true
	if fitting or shaker:
		_arm_end = clamp_head.position if shaker else fitting.position
	_pose_pressure = pressure
	_bucket_extension = _extension
	_leaf_drift = _drift if leaf else -1.0
	_glint = sparkle
	if leaf or sparkle > 0.0:
		_effect_position = to_local(arms.held.global_position) if arms.held.visible else claw

func _process(_delta: float) -> void:
	# Catch-up ticks must still move the wrist and held fruit at physics rate.
	if not _pose_changed or not is_visible_in_tree():
		return
	# Leave the pending pose intact until the camera can see it again.
	var bounds := BODY_BOUNDS.expand(_arm_end).expand(claw).expand(_basket).grow(64.0)
	if not get_viewport_rect().intersects(get_global_transform_with_canvas() * bounds):
		return
	_redraw_pose()

func _notification(what: int) -> void:
	# Planting can pan the camera while the orchard is paused.
	if what == NOTIFICATION_PAUSED and _pose_changed and is_node_ready() and is_visible_in_tree():
		_redraw_pose()

func _redraw_pose() -> void:
	_pose_changed = false
	if skin:
		skin.pose(_body, _time, _stride, _tuck)
	if _stack.visible:
		_stack.position = _body
	_gauge.position = _body + (skin.dial if skin else Vector2(14, -68))
	_gauge.rotation = lerpf(-2.6, -0.56, maxf(_pose_pressure, boost.charge))
	queue_redraw()
	var has_foreground := has_bucket or (not shaker and (_leaf_drift >= 0.0 or _glint > 0.0))
	if has_foreground or _had_foreground:
		foreground.queue_redraw()
	_had_foreground = has_foreground
	var tool: Node2D = clamp_head if shaker else fitting
	if tool and tool.grip != grip:
		tool.grip = grip
		tool.queue_redraw()

func _pose_tool() -> void:
	if vacuum.visible:
		vacuum.position = _shoulder()
		vacuum.suction = maxf(pressure, boost.power)
		return
	var tool: Node2D = clamp_head if shaker else fitting
	if not tool:
		return
	tool.position = _wrist()
	tool.rotation = (claw - tool.position).angle()

func _shoulder(side := 1.0) -> Vector2:
	return _body + Vector2(side * SHOULDER.x, SHOULDER.y)

func _idle_pose(delta: float) -> void:
	var free := not _moving and not working and not boost.active and _tuck == 0.0
	var waiting := idle.gesture < 0
	idle.tick(delta, free)
	if waiting and idle.gesture >= 0:
		idle_started.emit(idle.gesture == IdleGestures.GREET)
	_moving = false
	_nod = 0
	_nap = 0
	_idle_gaze = _gaze
	if idle.gesture == IdleGestures.GREET:
		# Give a little wave, or check the bucket when one is fitted.
		var lift := idle.amount()
		var jiggle := sin(idle.progress * TAU * 4) * lift
		_basket += Vector2(-7 * lift, -18 * lift + 3 * jiggle)
		_wave = 1.1 * lift + 0.25 * jiggle
		var focus := _basket if has_bucket else Vector2(-73, -99)
		if vacuum.visible:
			focus = vacuum.position + vacuum.mouth
		_idle_gaze = REST.lerp(focus, lift)
		_nod = (0.16 if vacuum.visible else -0.24) * lift + 0.03 * jiggle
	elif idle.gesture == IdleGestures.REST:
		_nap = idle.amount()
		_nod = (0.18 + 0.06 * sin(idle.progress * TAU * 2)) * _nap
		_basket.y += 4 * _nap
	_surging = boost.active and not working
	head.position = _body + Vector2(-9 * _kick, -125 + 5 * _nap)
	var look := (_idle_gaze - head.position).normalized()
	head.rotation = look.y * 0.09 - 0.21 * _kick + _nod
	var opening := clampf(absf(_blink_in + 0.07) / 0.07, 0.07, 1.0 - 0.93 * _nap)
	var speed := 1.0 + 0.45 * _stride + 1.2 * boost.power + (0.35 if working else 0.0)
	head.animate(delta * speed, look, opening, happy, _nap > 0.84)

func _engine_pose() -> void:
	engine.charge = boost.charge
	var kick := 0.0 if working else boost.power
	if kick > 0.0:
		if _kick == 0.0:
			steam.restart()
		var wave := TAU * 4.0 * boost.phase
		_body += Vector2(-8, -3 + 2 * cos(wave)) * kick
		_basket += Vector2(-11 + 5 * cos(wave), -14 + 17 * sin(wave - 1.2)) * kick
		if vacuum.visible:
			_gaze = vacuum.transform * vacuum.mouth
		else:
			claw = REST + Vector2(-11 + 12 * cos(wave), -31 - 54 * sin(wave)) * kick
			twist = -0.55 * cos(wave) * kick
			grip = (0.4 + 0.4 * sin(wave + 0.6)) * kick
			_gaze = claw
	elif _kick > 0.0:
		twist = 0.0
		grip = 0.0
		# A pick starts its reach from the last position of the swinging arm.
		if not working:
			claw = REST
			_gaze = REST
	_kick = kick

func _motion() -> Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE).set_speed_scale(rate)

func watch_fruit(target: Node2D) -> void:
	_gaze = to_local(target.global_position) if target else REST

func lower_hand() -> void:
	await arms.pick_up(rate)

func finish_pickup(sprite: Sprite2D) -> void:
	if sprite:
		arms.lift_fruit(sprite)
		steam.restart()
	await arms.finish_pickup()
	_gaze = REST
	happy = false
	sparkle = 0.0
	pressure = 0.0

func raise_hand() -> void:
	var motion := _motion()
	motion.tween_property(self, "claw", REST, 0.36)
	motion.parallel().tween_property(self, "grip", 0.0, 0.12)
	motion.parallel().tween_property(self, "pressure", 0.0, 0.36)
	await motion.finished
	_gaze = REST

func _lift_in_place(t: float, start: Vector2, fruit: Node2D) -> void:
	claw = start.lerp(Vector2(86, -94), t) + Vector2(8 * sin(t * PI), 0)
	_gaze = claw
	fruit.global_position = to_global(claw - FRUIT_CENTER)

func suck_in(sprite: Sprite2D, index: int, burst := false) -> void:
	# Collection has committed. Fly a visual copy so the pickup can't be
	# collected twice or saved halfway down the hose.
	var fruit := Sprite2D.new()
	fruit.texture = sprite.texture
	fruit.modulate = sprite.modulate
	add_child(fruit)
	fruit.global_transform = sprite.global_transform
	sprite.hide()
	if index == 0:
		steam.restart()
	var start := fruit.global_position
	var initial := fruit.scale
	var pull := fruit.create_tween()
	if not burst:
		pull.set_speed_scale(rate)
		pull.tween_interval(index * 0.06)
	pull.tween_method(func(t: float):
		var arc := Vector2.UP * (52 if burst else 26 + 9*index)
		fruit.global_position = start.lerp(vacuum.to_global(vacuum.mouth), t) + arc * sin(PI*t)
		fruit.rotation = t * PI * 1.7
		fruit.scale = initial * (1.0 - smoothstep(0.45, 1.0, t))
	, 0.0, 1.0, 0.39)
	pull.tween_callback(fruit.queue_free)

func _contact_point(point: Vector2) -> Vector2:
	# A reach can start in midair. Aim from the pose at touchdown.
	return to_local(point) + Vector2.UP * altitude

func clamp_trunk(point: Vector2) -> void:
	_gaze = _contact_point(point)
	_catch_position = Vector2(_gaze.x, -34)
	var motion := _motion()
	motion.tween_property(self, "pressure", 1.0, 0.2)
	motion.parallel().tween_property(self, "claw", _gaze, 0.32)
	if has_bucket:
		motion.parallel().tween_property(self, "_extension", 1.0, 0.4)
	motion.tween_property(self, "grip", 1.0, 0.15)
	motion.tween_callback(steam.restart)
	await motion.finished

func shake_trunk(crop: Array) -> void:
	# Keep the original fruit in each tree's active list for mid-shake saves.
	# Only the draw layer changes so the fruit passes behind the bucket rim.
	var tree: Node = crop[0].get_parent() if not crop.is_empty() else null
	for fruit in crop:
		fruit.reparent($HeldFruit)
	crop.sort_custom(func(a, b): return a.position.x < b.position.x)
	var motion := _motion()
	var start := claw
	motion.tween_method(func(t: float):
		claw.x = start.x - 5.0 * sin(t * TAU * 4) * sin(t * PI)
		pressure = 1.0 + 0.4 * sin(t * TAU * 4)
	, 0.0, 1.0, 0.68).set_trans(Tween.TRANS_LINEAR)
	for i in crop.size():
		var fruit: Node2D = crop[i]
		var spread := 0.0 if crop.size() == 1 else i / float(crop.size() - 1) - 0.5
		var landing := _catch_position + Vector2(46 * spread, -16 - 6 * (i % 2))
		var delay := 0.09 + 0.09 * mini(i, 4)
		var drop := _drop_into_bucket.bind(fruit, fruit.position, landing)
		motion.parallel().tween_method(drop, 0.0, 1.0, 0.61).set_delay(delay).set_trans(Tween.TRANS_LINEAR)
	if not crop.is_empty():
		motion.tween_callback(func():
			happy = true
			_gaze = _catch_position
		)
		motion.tween_interval(0.18)
	await motion.finished
	for fruit in crop:
		fruit.reparent(tree)

func _drop_into_bucket(t: float, fruit: Node2D, start: Vector2, landing: Vector2) -> void:
	# The shake kicks the fruit sideways, then gravity carries it down.
	fruit.position.x = lerpf(start.x, landing.x, t * (2.0 - t))
	fruit.position.y = lerpf(start.y, landing.y, t * t) - 22.0 * sin(PI * t)
	fruit.global_rotation = transform.x.x * signf(landing.x - start.x) * sin(PI * t) * 0.6

func fold_bucket() -> void:
	var motion := _motion()
	motion.tween_property(self, "grip", 0.0, 0.15)
	motion.tween_property(self, "claw", REST, 0.29)
	motion.parallel().tween_property(self, "pressure", 0.0, 0.29)
	if has_bucket:
		motion.parallel().tween_property(self, "_extension", 0.0, 0.4)
	await motion.finished
	happy = false
	_gaze = REST

func reach_for(point: Vector2) -> void:
	var goal := _contact_point(point) + FRUIT_CENTER
	_gaze = goal
	var motion := _motion()
	motion.tween_property(self, "pressure", 1.0, 0.26)
	motion.parallel().tween_property(self, "claw", Vector2(78, -106), 0.26)
	motion.tween_callback(steam.restart)
	# Each sleeve slides to its stop before the next one extends.
	motion.tween_callback(extending.emit)
	for stop in [0.34, 0.67, 1.0]:
		motion.tween_property(self, "claw", Vector2(78, -106).lerp(goal, stop), 0.17)
	motion.tween_property(self, "grip", 1.0, 0.13)
	await motion.finished

func stow(fruit: Node2D) -> void:
	# Draw the fruit between the boiler and basket rim, all on Rivet's layer.
	var tree := fruit.get_parent()
	fruit.reparent($HeldFruit)
	var motion := _motion()
	if not has_bucket:
		motion.tween_method(_lift_in_place.bind(claw, fruit), 0.0, 1.0, 0.48)
		motion.parallel().tween_property(self, "sparkle", 1.0, 0.2).set_delay(0.28)
		motion.tween_callback(func(): happy = true)
		motion.tween_interval(0.16)
		motion.tween_property(self, "sparkle", 0.0, 0.15)
		await motion.finished
		fruit.reparent(tree)
		happy = false
		return
	motion.tween_property(self, "twist", 0.3, 0.16)
	motion.parallel().tween_property(self, "sparkle", 1.0, 0.16)
	motion.parallel().tween_property(fruit, "global_rotation", 0.3 * transform.x.x, 0.16)
	motion.tween_method(_withdraw.bind(claw, fruit), 0.0, 1.0, 0.38)
	motion.parallel().tween_property(self, "sparkle", 0.0, 0.2)
	motion.parallel().tween_property(self, "twist", -0.38, 0.38)
	motion.tween_property(self, "grip", 0.0, 0.08)
	motion.tween_method(_toss.bind(fruit), 0.0, 1.0, 0.52).set_trans(Tween.TRANS_LINEAR)
	motion.parallel().tween_property(self, "claw", REST, 0.35)
	motion.parallel().tween_property(self, "twist", 0.0, 0.35)
	motion.parallel().tween_property(self, "pressure", 0.0, 0.43)
	motion.tween_callback(steam.restart)
	motion.tween_callback(func(): happy = true)
	motion.tween_interval(0.39)
	await motion.finished
	fruit.reparent(tree)
	happy = false
	_gaze = REST

func _withdraw(t: float, start: Vector2, fruit: Node2D) -> void:
	claw = start.lerp(THROW, t)
	_gaze = claw
	fruit.global_position = to_global(claw - FRUIT_CENTER)

func _toss(t: float, fruit: Node2D) -> void:
	# A short ballistic arc clears the lid and lands inside the basket rim.
	_gaze = (THROW - FRUIT_CENTER).lerp(CATCH, t) + Vector2.UP * 372.0 * t * (1.0 - t)
	fruit.global_position = to_global(_gaze)
	fruit.global_rotation = transform.x.x * lerpf(0.3, 0.0, t)

func miss() -> void:
	leaf = true
	_drift = 0.0
	var motion := _motion()
	motion.tween_property(self, "claw", Vector2(89, -118), 0.35)
	motion.parallel().tween_property(self, "pressure", 0.0, 0.35)
	_gaze = Vector2(89, -118)
	motion.tween_interval(0.18)
	await motion.finished
	_blink_in = 0.0
	motion = _motion()
	motion.tween_property(self, "grip", 0.0, 0.15)
	motion.parallel().tween_property(self, "claw", REST, 0.24)
	motion.parallel().tween_property(self, "_drift", 1.0, 0.44).set_ease(Tween.EASE_IN)
	await motion.finished
	leaf = false
	_gaze = REST

func _part(region: Rect2, center: Vector2, size: Vector2, angle := 0.0) -> void:
	draw_set_transform(center, angle)
	draw_texture_rect_region(PARTS, Rect2(-size * 0.5, size), region)

func _draw_shadow() -> void:
	_shadow.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.135))
	_shadow.draw_circle(Vector2.ZERO, 58.0, Color(0.18, 0.08, 0.0, 0.32), true, -1, true)

func _draw() -> void:
	if wheels:
		Wheels.draw_tire(self, Vector2(21, -28), _wheel_angle, false)
	elif not tracks.visible:
		for side in [1.0, -1.0]:
			var lift := maxf(-sin(_phase) * side, 0.0) * _stride
			var foot := Vector2(side * (22 + 14 * cos(_phase) * _stride + 4 * _pose_pressure), -18 - 11 * lift)
			var angle := -0.32 * lift * cos(_phase)
			if _tuck > 0.0:
				foot += Vector2(-6, -9 + 2 * sin(_time * 7.0 + side)) * _tuck
				angle += (0.32 + 0.12 * side) * _tuck
			_part(BOOT, foot, Vector2(44, 37), angle)
	if fitting or shaker:
		if skin:
			_part(GEAR, _shoulder(), Vector2(24, 24), _pose_pressure)
		_draw_arm()
	if skin:
		draw_set_transform(_body)
		draw_texture_rect_region(RivetSkin.ATLAS, RivetSkin.TANK, skin.boiler)
	else:
		_part(BOILER, _body + Vector2(0, -64), Vector2(98, 86))
	if wheels:
		Wheels.draw_tire(self, Vector2(-42, -25), _wheel_angle, true)
	if not has_bucket:
		return
	var axle := _shoulder(-1.0)
	var elbow := _basket.lerp(Vector2(-55, -32), _bucket_extension)
	var bar := elbow - axle
	_part(TUBE, axle + bar * 0.5, Vector2(bar.length(), 12), bar.angle())
	if _bucket_extension > 0.0:
		var rail := _basket - elbow
		_part(TUBE, elbow + rail * 0.5, Vector2(rail.length(), 10), rail.angle())
		_part(TUBE, elbow + rail * 0.25, Vector2(rail.length() / 2, 14), rail.angle())
		_part(CUFF, elbow + rail * 0.5, Vector2(10, 17), rail.angle())
		_part(GEAR, elbow, Vector2(20, 20), _bucket_extension * TAU)
	_part(GEAR, axle, Vector2(36, 35), _pose_pressure * 1.65 + _phase * 0.25)
	_part(BASKET, _basket, _bucket_size)

func _draw_gauge() -> void:
	_gauge.draw_line(Vector2(-3, 0), Vector2(10.5, 0), INK, 3.0, true)
	_gauge.draw_line(Vector2.ZERO, Vector2(10, 0), Color("#d62b14"), 1.6, true)
	_gauge.draw_circle(Vector2.ZERO, 3.2, INK, true, -1, true)
	_gauge.draw_circle(Vector2.ZERO, 2.0, Color("#ffbe3c"), true, -1, true)

func _wrist() -> Vector2:
	# Rotate around the held fruit so the pads stay centered on its skin.
	var angle := (claw - _body - SHOULDER).angle() + twist
	return claw - Vector2.from_angle(angle) * 24.0

func _draw_arm() -> void:
	var shoulder := _shoulder()
	var axis := _arm_end - shoulder
	var length := axis.length()
	draw_set_transform(shoulder, axis.angle())
	var x := 0.0
	for i in 3:
		var width := 17.0 - i * 2.0
		var span := minf(length - x, 76.0) if i < 2 else length - x
		if span <= 0.0:
			break
		draw_texture_rect_region(PARTS, Rect2(x, -width / 2, span, width), TUBE)
		draw_texture_rect_region(PARTS, Rect2(x - 3, -width / 2 - 3, 12, width + 6), CUFF)
		x += span
	draw_texture_rect_region(PARTS, Rect2(length - 9, -11, 14, 22), CUFF)

func _draw_stack() -> void:
	var center := Vector2(-51, -111)
	var socket := center + Vector2(0,20).rotated(-0.18)
	var seat := Vector2(-39,-83)
	_stack.draw_line(seat,socket,INK,11,true)
	_stack.draw_line(seat,socket,Color("#db8123"),6,true)
	_stack.draw_circle(seat,6,INK,true,-1,true)
	_stack.draw_circle(seat,4.4,Color("#ef9624"),true,-1,true)
	_stack.draw_set_transform(center, -0.18)
	_stack.draw_texture_rect_region(PARTS, Rect2(-15,-26,30,52), STACK)

func _draw_foreground() -> void:
	if has_bucket:
		var rim := Rect2(_basket - _bucket_size * Vector2(0.5, 0.112), _bucket_size * Vector2(1, 0.612))
		foreground.draw_texture_rect_region(PARTS, rim, Rect2(772, 620, 351, 175))
	if shaker:
		return
	if _leaf_drift >= 0.0:
		var pos := _effect_position + Vector2(22 * sin(_leaf_drift * PI), 76 * _leaf_drift)
		var size := 1.0 - smoothstep(0.72, 1.0, _leaf_drift)
		foreground.draw_set_transform(pos, -0.65 + 4.0 * _leaf_drift, Vector2(1, 0.5) * size)
		foreground.draw_circle(Vector2.ZERO, 13, Color("#28400e"))
		foreground.draw_circle(Vector2.ZERO, 11, Color("#96c632"))
		foreground.draw_line(Vector2(-10, 0), Vector2(12, 0), Color("#436515"), 2.0)
	if _glint > 0.0:
		_draw_glints(_effect_position)

func _draw_glints(point: Vector2) -> void:
	for side in [-1, 1]:
		var p := point + Vector2(side * 34, -14 + side * 8)
		foreground.draw_set_transform(p, 0.0, Vector2.ONE * _glint)
		foreground.draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(-2, -2),
			Vector2(0, -14), Vector2(2, -2), Vector2(10, 0), Vector2(2, 2),
			Vector2(0, 14), Vector2(-2, 2)]), Color("#fff8aa"))
