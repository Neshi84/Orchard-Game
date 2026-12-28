extends Node2D

## Shared by the working rigs, the bench portrait and the parts drawer.
## Local coordinates are orchard pixels, facing right.
const ATLAS = preload("res://assets/rivet.png")
const GEAR := Rect2(440, 507, 300, 289)
const INK := Color("#341608")
const DARK := Color("#582811")
const RUST := Color("#a94c13")
const GOLD := Color("#f69923")
const LIGHT := Color("#ffdc72")
const SHINE := Color("#fff4ce")
const BOUNDS := Rect2(-65, -80, 205, 210)
const CAP := Vector2(0, -25)
var kind: String:
	set(value):
		if kind == value:
			return
		kind = value
		# The same engine mount switches between twin and experimental.
		if is_node_ready():
			_update_animation()
			queue_redraw()
			if _flywheel:
				_flywheel.queue_redraw()
var travel := 0.0
var _tracks_moved := false
var _wheels: Array[Node2D] = []
var _flywheel: Node2D
var _glass: Node2D
var _cage: Node2D
var _sparks: Node2D
var _drawn_charge := -1.0
var _bell: Node2D
var _cuff: Node2D
var _rim: Node2D
var _wind: Node2D
var clock := 0.0
var charge := 0.0
var grip := 0.0
var suction := 0.0
var mouth: Vector2:
	get:
		# Gameplay and the drawn intake must agree even in a headless game.
		return Vector2(57 + 12 * suction, 31 + 22 * suction + 2 * sin(clock * 4))

func _init(item: String) -> void:
	kind = item
	process_priority = 1
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _ready() -> void:
	visibility_changed.connect(_update_animation)
	_update_animation()

func _update_animation() -> void:
	var shown := is_visible_in_tree()
	set_process(shown and (kind in ["twin", "experimental", "vacuum"] or _tracks_moved))
	if not shown:
		return
	match kind:
		"tracks":
			if _wheels.is_empty():
				_build_tracks()
		"twin", "experimental":
			_setup_engine()
		"vacuum":
			if not _bell:
				_layer(_draw_hub)
				_bell = _layer(_draw_bell)
				_cuff = _layer(func(canvas: Node2D): _collar(0, 10, canvas))
				_rim = _layer(_draw_rim)
				_wind = _layer(_draw_wind)
			_pose_vacuum()

func _layer(paint: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.draw.connect(paint.bind(layer))
	add_child(layer)
	return layer

func _process(delta: float) -> void:
	if kind != "tracks":
		# The vacuum's mouth is also a gameplay coordinate off camera.
		clock += delta
	if get_viewport_rect().intersects(get_global_transform_with_canvas() * BOUNDS):
		_redraw_gear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_processing() and is_visible_in_tree():
		_redraw_gear()

func _redraw_gear() -> void:
	if _tracks_moved:
		_tracks_moved = false
		for i in _wheels.size():
			_wheels[i].rotation = travel / (12.0 if i % 2 == 0 else -7.3)
		set_process(false)
	elif _flywheel:
		_pose_engine()
	elif _bell:
		_pose_vacuum()
	queue_redraw()

func roll(distance: float) -> void:
	travel += distance
	_tracks_moved = true
	set_process(is_visible_in_tree())

func _draw() -> void:
	match kind:
		"tracks": _draw_links()
		"twin": _cylinders()
		"experimental": _coil()
		"vacuum": _hose()
		"shaker": _clamp()

func _pin(point: Vector2, radius: float, canvas: Node2D = self) -> void:
	canvas.draw_circle(point, radius, INK, true, -1, true)
	canvas.draw_circle(point, radius * 0.75, GOLD, true, -1, true)
	canvas.draw_circle(point - Vector2.ONE * radius * 0.17, radius * 0.43, LIGHT, true, -1, true)

func _build_tracks() -> void:
	# Retain the bands below the moving links and rotate the five wheels
	# above them. Only equipped tracks need these layers.
	var bands := _layer(_draw_bands)
	bands.show_behind_parent = true
	for i in range(-2, 3):
		var wheel := Node2D.new()
		wheel.position.x = i * 17
		wheel.draw.connect(_draw_wheel.bind(wheel, 12.0 if i % 2 == 0 else 7.3))
		_wheels.append(wheel)
		add_child(wheel)

func _draw_wheel(wheel: Node2D, radius: float) -> void:
	wheel.draw_circle(Vector2.ZERO, radius, DARK, true, -1, true)
	wheel.draw_texture_rect_region(ATLAS, Rect2(-radius, -radius, radius*2, radius*2), GEAR)
	_pin(Vector2.ZERO, radius * 0.36, wheel)

func _draw_bands(bands: Node2D) -> void:
	var a := Vector2(-34, 0)
	var b := Vector2(34, 0)
	for band in [[INK, 36], [Color("#554344"), 32], [INK, 26], [RUST, 23], [GOLD, 19]]:
		bands.draw_line(a, b, band[0], band[1], true)
		for point in [a, b]:
			bands.draw_circle(point, band[1] * 0.5, band[0], true, -1, true)

func _draw_links() -> void:
	# Traverse two straights and two semicircles. Bottom links stay planted.
	const RADIUS := 15.0
	const HALF := 68.0 + PI * RADIUS
	for i in 30:
		var d := fposmod(travel + i * HALF / 15.0, HALF * 2.0)
		var flip := 1.0 if d < HALF else -1.0
		d = fmod(d, HALF)
		var angle := maxf(0, d - 68.0) / RADIUS
		var p := Vector2(minf(d, 68.0) - 34, 0) + Vector2(0, -RADIUS).rotated(angle)
		draw_set_transform(p * flip, angle + (PI if flip < 0 else 0))
		draw_rect(Rect2(-3.6, -3.5, 7.2, 6.5), INK)
		draw_rect(Rect2(-2.8, -2.5, 5.6, 4.5), Color("#756369"))
		draw_rect(Rect2(-2.4, -2.4, 4.8, 1.3), Color("#bea69a"))

# Rounded brass collars with a rolled lip.
func _collar(y: float, width: float, canvas: Node2D = self) -> void:
	var a := Vector2(-width, y)
	var b := Vector2(width, y)
	canvas.draw_line(a, b, INK, 8.0, true)
	canvas.draw_line(a + Vector2.RIGHT, b + Vector2.LEFT, RUST, 5.5, true)
	canvas.draw_line(a + Vector2(1, -1), b + Vector2(-1, -1), GOLD, 3.5, true)
	canvas.draw_line(a + Vector2(2, -1.5), Vector2(1, y-1.5), LIGHT, 1.5, true)

func _cylinders() -> void:
	for side in [-1, 1]:
		var stroke: float = side * sin(clock * 11.0)
		draw_set_transform(Vector2(side * 9, 0), side * 0.09)
		draw_rect(Rect2(-6, -18, 12, 40), INK)
		draw_rect(Rect2(-4, -17, 8, 37), Color("#776161"))
		draw_rect(Rect2(-3, -17, 2.8, 35), Color("#e8d7ba"))
		_collar(-18 + stroke * 3, 9)
		draw_rect(Rect2(-8, -8, 16, 24), INK)
		draw_rect(Rect2(-6, -7, 12, 21), RUST)
		draw_rect(Rect2(-5, -7, 7, 21), GOLD)
		draw_rect(Rect2(-4, -7, 2, 20), LIGHT)
		_collar(-7, 9)
		_collar(12, 9)

func _setup_engine() -> void:
	var experimental := kind == "experimental"
	if experimental and not _glass:
		# The arc passes in front of the glass but behind the brass cage.
		_glass = _layer(_draw_glass)
		_glass.show_behind_parent = true
		_cage = _layer(_draw_cage)
		_sparks = _layer(_draw_sparks)
	if _glass:
		_glass.visible = experimental
		_cage.visible = experimental
		_sparks.hide()
	if not _flywheel:
		_flywheel = _layer(_draw_flywheel)
	move_child(_flywheel, -1)
	_flywheel.position.y = 19 if experimental else 13
	_pose_engine()

func _pose_engine() -> void:
	_flywheel.rotation = clock * 3.2
	if kind != "experimental":
		return
	if charge != _drawn_charge:
		_drawn_charge = charge
		_glass.queue_redraw()
		_cage.queue_redraw()
	_sparks.visible = charge > 0.01
	if _sparks.visible:
		_sparks.queue_redraw()

func _draw_flywheel(canvas: Node2D) -> void:
	var radius := 10.0 if kind == "experimental" else 12.0
	canvas.draw_texture_rect_region(ATLAS, Rect2(-radius, -radius, radius * 2, radius * 2), GEAR)
	_pin(Vector2.ZERO, 3.8 if kind == "experimental" else 4.1, canvas)

func _draw_glass(canvas: Node2D) -> void:
	var glow := Color("#45eeff").lerp(Color("#fff89c"), charge)
	for i in 4:
		canvas.draw_circle(CAP, 13 + i * 4 + charge * 7, Color(glow, 0.06 + 0.09 * charge), true, -1, true)
	canvas.draw_rect(Rect2(-12, -17, 24, 37), INK)
	canvas.draw_rect(Rect2(-10, -16, 20, 31), Color("#232258"))
	canvas.draw_rect(Rect2(-8, -15, 16, 29), Color("#276485").lerp(glow, charge * 0.68))
	canvas.draw_line(Vector2(-7,-13), Vector2(-7,10), Color("#aafaff"), 1.8, true)

func _coil() -> void:
	var light := 0.5 + 0.5 * sin(clock * 5.0)
	var glow := Color("#45eeff").lerp(Color("#fff89c"), charge)
	var arc := PackedVector2Array()
	for i in 8:
		arc.append(Vector2(sin(clock * 19 + i * 2.6) * (4.0 + charge * 2.0), -14 + i * 4.0))
	draw_polyline(arc, glow, 4.0 + light, true)
	draw_polyline(arc, Color.WHITE, 1.5, true)

func _draw_cage(canvas: Node2D) -> void:
	var glow := Color("#45eeff").lerp(Color("#fff89c"), charge)
	for i in 3:
		var a := Vector2(-13, -4 + 8 * i)
		var b := a + Vector2(26, -6)
		canvas.draw_line(a, b, INK, 5, true)
		canvas.draw_line(a, b, GOLD, 3, true)
		canvas.draw_line(a, a.lerp(b, 0.5), LIGHT, 1.3, true)
	_collar(-16, 15, canvas)
	_collar(14, 15, canvas)
	_pin(CAP, 9.5, canvas)
	canvas.draw_circle(CAP, 6, Color("#12365e"), true, -1, true)
	canvas.draw_circle(CAP, 4 + 1.5 * charge, glow, true, -1, true)
	canvas.draw_circle(CAP - Vector2(1.5,2), 1.8, Color.WHITE, true, -1, true)

func _draw_sparks(canvas: Node2D) -> void:
	var glow := Color("#45eeff").lerp(Color("#fff89c"), charge)
	for i in 5:
		var ray := Vector2.from_angle(0.75 * i - 3.05)
		canvas.draw_line(CAP + ray * 11, CAP + ray * (15 + 7 * absf(sin(clock*19 + i))), Color(glow, charge), 2, true)

func _pose_vacuum() -> void:
	var angle := 0.67 + 0.28 * suction + 0.04 * sin(clock * 4)
	var intake := mouth
	_bell.transform = Transform2D(angle, intake - Vector2.from_angle(angle) * 25.0)
	_cuff.transform = Transform2D(angle - PI/2, _bell.position)
	_rim.transform = Transform2D(angle, Vector2(0.45,1), 0, intake)
	_wind.visible = suction > 0.0
	if _wind.visible:
		_wind.transform = Transform2D(angle, intake)
		_wind.queue_redraw()

func _hose() -> void:
	# Only the flexible hose and the suction streaks change shape.
	var end := _bell.position
	var points := PackedVector2Array()
	var bend := Vector2(22, -17)
	for i in 13:
		points.append(Vector2.ZERO.bezier_interpolate(bend, end - Vector2(11,9), end, i / 12.0))
	draw_polyline(points, INK, 15.0, true)
	draw_polyline(points, Color("#746367"), 11.0, true)
	for i in range(1, 12, 2):
		draw_set_transform(points[i], (points[i+1] - points[i-1]).angle())
		draw_rect(Rect2(-1.6,-6,3.2,12), DARK)
		draw_rect(Rect2(-1,-5,1.6,4), Color("#e9be82"))

func _draw_hub(canvas: Node2D) -> void:
	canvas.draw_texture_rect_region(ATLAS, Rect2(-14, -14, 28, 28), GEAR)
	_pin(Vector2.ZERO, 7.4, canvas)

func _draw_bell(canvas: Node2D) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-4, -7), Vector2(5, -9), Vector2(24, -20), Vector2(24, 20), Vector2(5, 9), Vector2(-4, 7)]), INK)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-2, -5), Vector2(6, -7), Vector2(23, -17), Vector2(23, 17), Vector2(6, 7), Vector2(-2, 5)]), RUST)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0, -5), Vector2(6, -7), Vector2(23, -17), Vector2(23, 6), Vector2(0, 3)]), GOLD)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(2, -4), Vector2(22, -14), Vector2(22, -8), Vector2(2, -1)]), LIGHT)

func _draw_rim(canvas: Node2D) -> void:
	for rim in [[22,INK], [20,GOLD], [17,LIGHT], [15,DARK], [12,INK]]:
		canvas.draw_circle(Vector2.ZERO, rim[0], rim[1], true, -1, true)

func _draw_wind(canvas: Node2D) -> void:
	for i in 5:
		var t := fmod(clock * 3.4 + i * 0.2, 1.0)
		var pos := Vector2(45 * (1 - t), (i - 2) * (13 - t * 10))
		canvas.draw_line(pos, pos + Vector2(9,0), Color(1,0.96,0.74,suction * sin(PI*t)), 1.8, true)

func _clamp() -> void:
	for side in [-1, 1]:
		draw_set_transform(Vector2.ZERO, side * (1.0 - grip) * 0.38, Vector2(1,side))
		var jaw := PackedVector2Array([Vector2(0, 0), Vector2(13, 18), Vector2(33, 18), Vector2(41, 11)])
		draw_polyline(jaw, INK, 13, true)
		draw_polyline(jaw, RUST, 9, true)
		draw_polyline(jaw, GOLD, 6, true)
		draw_line(Vector2(12,20), Vector2(33,20), LIGHT, 2.5, true)
		draw_rect(Rect2(13,8,19,8), INK)
		draw_rect(Rect2(15,9,15,5), Color("#c43720"))
		_pin(Vector2(13,18), 5)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(ATLAS, Rect2(-13,-13,26,26), GEAR)
	_pin(Vector2.ZERO, 5)
