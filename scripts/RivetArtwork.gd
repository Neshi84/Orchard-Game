extends Node2D

## All pivots are in game pixels, facing right with the origin between the boots.
const PARTS := preload("res://assets/rivet.png")
const BOILER := Rect2(208, 12, 551, 484)
const HEAD := Rect2(860, 48, 534, 418)
const STACK := Rect2(1468, 72, 240, 405)
const BOOT := Rect2(52, 508, 340, 286)
const GEAR := Rect2(440, 507, 300, 289)
const BASKET := Rect2(772, 509, 351, 286)
const TUBE := Rect2(1286, 590, 194, 132)
const CUFF := Rect2(1182, 568, 98, 176)
const FINGER := Rect2(1638, 521, 221, 142)
const REST := Vector2(90, -78)
const THROW := Vector2(80, -146)
const CATCH := Vector2(-62, -61)
const SHOULDER := Vector2(35, -80)
const FRUIT_CENTER := Vector2(0, 5)
const INK := Color("#371408")
const GearArt = preload("res://scripts/assembly/GearArt.gd")
const Gear = preload("res://scripts/assembly/RobotGear.gd")
const Swivel = preload("res://scripts/RobotSwivel.gd")
const ENAMEL = preload("res://assets/robot_enamel.gdshader")

var tracks := GearArt.new("tracks")
var engine := GearArt.new("twin")
var boost := preload("res://scripts/assembly/ExperimentalEngine.gd").new()
var clamp_head := GearArt.new("shaker")
var shaker := false
var working := false
var _kick := 0.0
var rate: float:
	get: return Gear.TWIN_SPEED if engine.visible and not boost.enabled else 1.0 + boost.power

var claw := REST
var grip := 0.0
var pressure := 0.0
var twist := 0.0
var sparkle := 0.0
var happy := false
var leaf := false
var _drift := 0.0
var _gaze := REST
var _time := 0.0
var _phase := 0.0
var _stride := 0.0
var _blink_in := 2.0
var _body := Vector2.ZERO
var _basket := Vector2.ZERO
var _moving := false
var _nod := 0.0
var _nap := 0.0
var _idle_gaze := REST
var swivel: Swivel

@onready var steam: CPUParticles2D = $Steam
@onready var foreground: Node2D = $Foreground

func _ready() -> void:
	foreground.draw.connect(_draw_foreground)
	material = ShaderMaterial.new()
	material.shader = ENAMEL
	material.set_shader_parameter("rivet", true)
	swivel = Swivel.new(material, true)
	add_child(swivel)
	move_child(swivel, foreground.get_index())
	for module in [tracks, engine, clamp_head]:
		module.hide()
		add_child(module)
		module.show_behind_parent = module != clamp_head
	tracks.position = Vector2(0, -18)

func configure(parts: Array, paint: Color) -> void:
	tracks.visible = "tracks" in parts
	boost.equip("experimental" in parts)
	engine.kind = "experimental" if boost.enabled else "twin"
	engine.visible = boost.enabled or "twin" in parts
	engine.queue_redraw()
	material.set_shader_parameter("enamel", paint)

func walk(distance: float) -> void:
	_moving = true
	if tracks.visible:
		tracks.roll(distance)
		return
	_phase += distance * TAU / 88.0
	_stride = 1.0

func _physics_process(delta: float) -> void:
	_time += delta
	_blink_in -= delta
	if _blink_in < -0.14:
		_blink_in = randf_range(2.4, 4.5)
		if pressure == 0.0 and not steam.emitting:
			steam.restart()
	_stride = maxf(0.0, _stride - delta * 6.0)
	var bob := absf(sin(_phase)) * _stride
	_body = Vector2(2.2 * cos(_phase) * _stride, sin(_time * 3.8) * 1.1 - 4.0 * bob + pressure * 2.0)
	_basket = _body + Vector2(-62 - 4 * sin(_phase) * _stride, -45 + 3.0 * bob)
	_engine_pose()
	_idle_pose(delta)
	var side := cos(swivel.yaw)
	var depth := sin(swivel.yaw)
	engine.position = _body + Vector2(-50 * side + 19 * depth, -116 - 6 * depth)
	engine.show_behind_parent = depth + 0.38 * side >= 0
	steam.position = engine.position + Vector2(-6 * side, -20)
	clamp_head.visible = shaker
	if shaker:
		clamp_head.show_behind_parent = swivel.visible and depth <= 0
		clamp_head.position = _turn_wrist() if swivel.visible else _wrist()
		clamp_head.rotation = _turn_heading() if swivel.visible else (claw - _wrist()).angle()
		clamp_head.grip = grip
		clamp_head.queue_redraw()
	queue_redraw()
	foreground.queue_redraw()

func _idle_pose(delta: float) -> void:
	var free := not _moving and not working and not boost.active
	_moving = false
	swivel.idle(delta, free, _moving and not boost.active)
	_nod = 0
	_nap = 0
	_idle_gaze = _gaze
	if swivel.gesture == swivel.GREET:
		# Lift the basket, peer inside, then give it an inquisitive jiggle.
		var lift := swivel.amount()
		var jiggle := sin(swivel.progress * TAU * 4) * lift
		_basket += Vector2(-7 * lift, -18 * lift + 3 * jiggle)
		_idle_gaze = REST.lerp(_basket, lift)
		_nod = -0.24 * lift + 0.03 * jiggle
	elif swivel.gesture == swivel.REST:
		_nap = swivel.amount()
		_nod = (0.18 + 0.06 * sin(swivel.progress * TAU * 2)) * _nap
		_basket.y += 4 * _nap
	swivel.position = _body + Vector2(0, -68)
	swivel.pose(swivel.idle_angle(), 1.0 - clampf(absf(_blink_in + 0.07) / 0.07, 0.07, 1.0))

func _engine_pose() -> void:
	engine.charge = boost.charge
	var kick := 0.0 if working else boost.power
	if kick > 0.0:
		if _kick == 0.0:
			steam.restart()
		var wave := TAU * 4.0 * boost.phase
		_body += Vector2(-8, -3 + 2 * cos(wave)) * kick
		_basket += Vector2(-11 + 5 * cos(wave), -14 + 17 * sin(wave - 1.2)) * kick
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

func clamp_trunk(point: Vector2) -> void:
	_gaze = to_local(point)
	var motion := _motion()
	motion.tween_property(self, "pressure", 1.0, 0.2)
	motion.parallel().tween_property(self, "claw", _gaze, 0.32)
	motion.tween_property(self, "grip", 1.0, 0.15)
	motion.tween_callback(steam.restart)
	await motion.finished

func shake_trunk(loosen: Callable) -> void:
	var motion := _motion()
	var start := claw
	motion.tween_method(func(t: float):
		claw.x = start.x - 5.0 * sin(t * TAU * 4) * sin(t * PI)
		pressure = 1.0 + 0.4 * sin(t * TAU * 4)
	, 0.0, 1.0, 0.68).set_trans(Tween.TRANS_LINEAR)
	motion.parallel().tween_callback(loosen).set_delay(0.16)
	motion.tween_property(self, "grip", 0.0, 0.15)
	motion.tween_property(self, "claw", REST, 0.29)
	motion.parallel().tween_property(self, "pressure", 0.0, 0.29)
	await motion.finished
	_gaze = REST

func reach_for(point: Vector2) -> void:
	var goal := to_local(point) + FRUIT_CENTER
	_gaze = goal
	var motion := _motion()
	motion.tween_property(self, "pressure", 1.0, 0.26)
	motion.parallel().tween_property(self, "claw", Vector2(78, -106), 0.26)
	motion.tween_callback(steam.restart)
	# Each sleeve slides to its stop before the next one extends.
	for stop in [0.34, 0.67, 1.0]:
		motion.tween_property(self, "claw", Vector2(78, -106).lerp(goal, stop), 0.17)
	motion.tween_property(self, "grip", 1.0, 0.13)
	await motion.finished

func stow(fruit: Node2D) -> void:
	# Draw the fruit between the boiler and basket rim, all on Rivet's layer.
	var tree := fruit.get_parent()
	fruit.reparent($HeldFruit)
	var motion := _motion()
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

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.135))
	draw_circle(Vector2.ZERO, 58.0, Color(0.18, 0.08, 0.0, 0.32), true, -1, true)
	if not tracks.visible:
		for side in [1.0, -1.0]:
			var lift := maxf(-sin(_phase) * side, 0.0) * _stride
			var foot := Vector2(side * (22 + 14 * cos(_phase) * _stride + 4 * pressure), -18 - 11 * lift)
			_part(BOOT, foot, Vector2(44, 37), -0.32 * lift * cos(_phase))
	if swivel.visible:
		_draw_turn_tool(self, false)
		_part(BOILER, _body + Vector2(0, -64), Vector2(98, 86))
		return
	if not engine.visible:
		_part(STACK, _body + Vector2(-51, -111), Vector2(30, 52), -0.18)
	_draw_arm()
	_part(BOILER, _body + Vector2(0, -64), Vector2(98, 86))
	_draw_gauge()
	_draw_head()
	var axle := _body + Vector2(-41, -81)
	var bar := _basket - axle
	_part(TUBE, axle + bar * 0.5, Vector2(bar.length(), 12), bar.angle())
	_part(GEAR, _body + Vector2(-41, -81), Vector2(36, 35), pressure * 1.65 + _phase * 0.25)
	_part(BASKET, _basket, Vector2(54, 44))

func _draw_gauge() -> void:
	draw_set_transform(_body + Vector2(14, -68), lerpf(-2.6, -0.56, maxf(pressure, boost.charge)))
	draw_line(Vector2(-3, 0), Vector2(10.5, 0), INK, 3.0, true)
	draw_line(Vector2.ZERO, Vector2(10, 0), Color("#d62b14"), 1.6, true)
	draw_circle(Vector2.ZERO, 3.2, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 2.0, Color("#ffbe3c"), true, -1, true)

func _draw_head() -> void:
	var dome := _body + Vector2(-9 * _kick, -125 + 5 * _nap)
	var look := (_idle_gaze - dome).normalized()
	var tilt := look.y * 0.09 - 0.21 * _kick + _nod
	_part(HEAD, dome, Vector2(88, 69), tilt)
	var blink := clampf(absf(_blink_in + 0.07) / 0.07, 0.07, 1.0 - 0.93 * _nap)
	for x in [-2.0, 24.0]:
		var eye := dome + Vector2(x, 6).rotated(tilt)
		draw_set_transform(eye, tilt, Vector2(0.88, blink))
		if _nap > 0.84:
			draw_set_transform(eye, tilt)
			draw_arc(Vector2(0, -3), 5.8, 0.38, PI - 0.38, 12, INK, 2.9, true)
		elif happy:
			draw_arc(Vector2(0, 2), 5.4, PI, TAU, 14, INK, 3.6, true)
		else:
			draw_circle(Vector2.ZERO, 8.6, Color("#fff5d8"), true, -1, true)
			draw_circle(look * 3.4, 5.2, INK, true, -1, true)
			draw_circle(look * 3.4 + Vector2(-1.4, -2.2), 1.25, Color.WHITE, true, -1, true)
	draw_set_transform(dome, tilt)
	draw_arc(Vector2(11, 12), 6.4, 0.38, PI - 0.38, 16, INK, 3.3, true)

func _wrist() -> Vector2:
	# Rotate around the held fruit so the pads stay centered on its skin.
	var angle := (claw - _body - SHOULDER).angle() + twist
	return claw - Vector2.from_angle(angle) * 24.0

func _draw_arm() -> void:
	var shoulder := _body + SHOULDER
	var axis := _wrist() - shoulder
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

func _turn_wrist() -> Vector2:
	return _body + Vector2(66 * cos(swivel.yaw), -78 + 17 * sin(swivel.yaw))

func _turn_heading() -> float:
	return Vector2(cos(swivel.yaw), 0.46 * sin(swivel.yaw)).angle()

func _draw_turn_tool(canvas: Node2D, front: bool) -> void:
	var side := cos(swivel.yaw)
	var depth := sin(swivel.yaw)
	if not engine.visible and front == (depth + 0.38 * side < 0):
		canvas.draw_set_transform(engine.position + Vector2(0, 5), -0.18 * side)
		canvas.draw_texture_rect_region(PARTS, Rect2(-15, -26, 30, 52), STACK)
	if front == (depth <= 0):
		var gear := _body + Vector2(-41 * side, -81 - 8 * depth)
		var basket := _body + Vector2(-62 * side, -45 - 13 * depth)
		var link := basket - gear
		canvas.draw_set_transform(gear, link.angle())
		canvas.draw_texture_rect_region(PARTS, Rect2(0, -6, link.length(), 12), TUBE)
		canvas.draw_set_transform(gear, swivel.yaw * 2)
		canvas.draw_texture_rect_region(PARTS, Rect2(-18, -17, 36, 35), GEAR)
		canvas.draw_set_transform(basket, 0.09 * depth)
		canvas.draw_texture_rect_region(PARTS, Rect2(-27, -22, 54, 44), BASKET)
	else:
		var shoulder := _body + Vector2(35 * side, -80 + 8 * depth)
		var pivot := _turn_wrist()
		var shaft := pivot - shoulder
		canvas.draw_set_transform(shoulder, shaft.angle())
		canvas.draw_texture_rect_region(PARTS, Rect2(0, -8, shaft.length(), 16), TUBE)
		canvas.draw_texture_rect_region(PARTS, Rect2(-4, -10, 11, 20), CUFF)
		if not shaker:
			_draw_fingers(canvas, pivot, _turn_heading())

func _draw_fingers(canvas: Node2D, pivot: Vector2, angle: float) -> void:
	for side in [1.0, -1.0]:
		var opening := lerpf(0.46, 0.15, grip)
		canvas.draw_set_transform(pivot, angle - side * opening, Vector2(1, side))
		canvas.draw_texture_rect_region(PARTS, Rect2(-5, -26, 42, 27), FINGER)
	canvas.draw_set_transform(pivot)
	canvas.draw_circle(Vector2.ZERO, 7.2, INK, true, -1, true)
	canvas.draw_circle(Vector2.ZERO, 5.2, Color("#df7b14"), true, -1, true)
	canvas.draw_circle(Vector2(-1, -1), 3.4, Color("#ffd567"), true, -1, true)

func _draw_foreground() -> void:
	if swivel.visible:
		_draw_turn_tool(foreground, true)
		return
	# Real fruit travels between the moving parts and these front edges.
	foreground.draw_texture_rect_region(PARTS, Rect2(_basket + Vector2(-27, -5), Vector2(54, 27)),
		Rect2(772, 620, 351, 175))
	if shaker:
		return
	var pivot := _wrist()
	var angle := (claw - pivot).angle()
	if leaf:
		var pos := claw + Vector2(22 * sin(_drift * PI), 76 * _drift)
		var size := 1.0 - smoothstep(0.72, 1.0, _drift)
		foreground.draw_set_transform(pos, -0.65 + 4.0 * _drift, Vector2(1, 0.5) * size)
		foreground.draw_circle(Vector2.ZERO, 13, Color("#28400e"))
		foreground.draw_circle(Vector2.ZERO, 11, Color("#96c632"))
		foreground.draw_line(Vector2(-10, 0), Vector2(12, 0), Color("#436515"), 2.0)
	_draw_fingers(foreground, pivot, angle)
	if sparkle > 0.0:
		for side in [-1, 1]:
			var p := claw + Vector2(side * 34, -14 + side * 8)
			foreground.draw_set_transform(p, 0.0, Vector2.ONE * sparkle)
			foreground.draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(-2, -2),
				Vector2(0, -14), Vector2(2, -2), Vector2(10, 0), Vector2(2, 2),
				Vector2(0, 14), Vector2(-2, 2)]), Color("#fff8aa"))
