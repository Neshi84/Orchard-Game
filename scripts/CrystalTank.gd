extends Node2D

const GLASS := preload("res://assets/crystal_tank.svg")
const SHEET := preload("res://assets/copper_workshop.png")
const FRUIT := preload("res://scripts/FruitLabel.gd").FRUIT_TEXTURES
const INK := Color("#391606")
const PITCH := 38.0

# Includes the raised cap and the rightmost spout at maximum capacity.
const BOUNDS := Rect2(-10, -218, 155, 280)

var rise := 0.0
var _contents: Array[StringName] = []
var _time := 0.0
var _arrivals: Array[float] = []
var _count := 0
var _last_rise := -1.0
var _animate_until := 0.0
var _glass: Node2D
var _counter: Node2D

func _build_layers() -> void:
	_glass = Node2D.new()
	_glass.show_behind_parent = true
	_glass.draw.connect(_draw_glass)
	add_child(_glass)
	_counter = Node2D.new()
	_counter.draw.connect(_draw_value)
	add_child(_counter)

func display(contents: Array[StringName]) -> void:
	if contents == _contents:
		return
	var old_size := _contents.size()
	_arrivals.resize(contents.size())
	_count = 0
	for i in contents.size():
		if contents[i] != &"":
			_count += 1
			if i >= old_size or contents[i] != _contents[i]:
				_arrivals[i] = _time
				_animate_until = _time + 0.32
	_contents = contents
	if not _glass:
		_build_layers()
	_glass.visible = not _contents.is_empty()
	_counter.visible = _glass.visible
	_counter.queue_redraw()
	queue_redraw()

func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if get_viewport_rect().intersects(get_global_transform_with_canvas() * BOUNDS):
		_update_art()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_visible_in_tree():
		_update_art()

func _update_art() -> void:
	if _contents.is_empty():
		return
	_glass.queue_redraw()
	if rise != _last_rise:
		_last_rise = rise
		queue_redraw()
	if _animate_until > 0.0:
		queue_redraw()
		if _time >= _animate_until:
			_animate_until = 0.0
	if _count == _contents.size():
		_counter.queue_redraw()

func _draw_glass() -> void:
	var height := 84.0 + rise
	_glass.draw_texture_rect_region(GLASS, Rect2(1, 16 - height, 86, height),
		Rect2(0, (168 - height) * 3, 258, height * 3))
	_draw_bubbles(height)

func _draw() -> void:
	if _contents.is_empty():
		return
	# Keep the slots and brass over the moving bubbles.
	if _contents.size() >= 6:
		for x in [6, 82]:
			draw_line(Vector2(x, -65 - rise), Vector2(x, 15), INK, 6, true)
			draw_line(Vector2(x, -65 - rise), Vector2(x, 15), Color("#eb8a13"), 3, true)
			draw_line(Vector2(x - 1, -65 - rise), Vector2(x - 1, 15), Color("#ffeb86"), 1, true)
	draw_texture_rect_region(SHEET, Rect2(77, -72, 64, 31), Rect2(1098, 457, 136, 62))
	draw_texture_rect_region(SHEET, Rect2(101, -41, 40, 18), Rect2(1149, 519, 85, 36))
	# Reuse the lower brass ring under the dome to leave the old joint behind.
	draw_texture_rect_region(SHEET, Rect2(-8, -128 - rise, 105, 51), Rect2(917, 345, 223, 102))
	draw_texture_rect_region(SHEET, Rect2(-8, -87 - rise, 149, 22), Rect2(917, 613, 317, 43))
	draw_texture_rect_region(SHEET, Rect2(-8, 6, 149, 52), Rect2(917, 613, 317, 104))
	for i in _contents.size():
		_draw_slot(i)
	_draw_counter()

func _draw_bubbles(height: float) -> void:
	for i in 18:
		var t := fposmod(_time * (17 + i % 5 * 3) + i * 37, height)
		var at := Vector2(13 + (i * 23) % 63 + 2 * sin(i + _time * 3), 16 - t)
		var radius := (1.5 + i % 3 * 0.65) * minf(1, minf(t, height - t) / 8)
		_glass.draw_circle(at, radius, Color(0.78, 1, 1, 0.52), true, -1, true)
		_glass.draw_circle(at - Vector2.ONE * radius * 0.3, radius * 0.42, Color.WHITE, true, -1, true)

func _draw_slot(i: int) -> void:
	var y := -33.0 - floori(i / 2.0) * PITCH
	var amount := smoothstep(8, 34, y + 64 + rise)
	if amount <= 0:
		return
	var empty := _contents[i] == &""
	draw_set_transform(Vector2(26 if i % 2 == 0 else 62, y), 0, Vector2.ONE * amount)
	draw_circle(Vector2(0, 1), 17, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 15.5, Color("#c3680d"), true, -1, true)
	draw_arc(Vector2.ZERO, 14, 3.1, 5.9, 20, Color("#ffe175"), 3, true)
	draw_circle(Vector2.ZERO, 12.5, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 11.4, Color("#09637b") if empty else Color("#ffd994"), true, -1, true)
	if empty:
		draw_arc(Vector2.ZERO, 9, 3.6, 4.8, 10, Color("#4ba0ac"), 1.6, true)
	else:
		var pop := clampf((_time - _arrivals[i]) / 0.32, 0.0, 1.0)
		var r := 12.0 * (smoothstep(0, 0.4, pop) + 0.24 * sin(PI * pop))
		var icon: Texture2D = FRUIT[_contents[i]]
		var size := icon.get_size() * (2 * r / maxf(icon.get_width(), icon.get_height()))
		draw_texture_rect(icon, Rect2(-size / 2, size), false)
	draw_set_transform(Vector2.ZERO)

func _draw_counter() -> void:
	var full := _count == _contents.size()
	var lamp := Color("#ffad16") if full else Color("#5ffff3")
	draw_line(Vector2(29, 17), Vector2(59, 17), INK, 19, true)
	for x in [29, 59]:
		var center := Vector2(x, 17)
		draw_circle(center, 9.5, INK, true, -1, true)
		draw_circle(center, 5, Color("#583421"), true, -1, true)
		if _count:
			draw_circle(center, 3.6, lamp, true, -1, true)
			draw_circle(center - Vector2.ONE, 1.3, Color.WHITE, true, -1, true)

func _draw_value() -> void:
	if _count == _contents.size():
		var glow := Color(Color("#ffad16"), 0.26 + 0.17 * sin(_time * 5))
		for x in [29, 59]:
			_counter.draw_circle(Vector2(x, 17), 9, glow, true, -1, true)
	_counter.draw_string(ThemeDB.fallback_font, Vector2(31, 22), "%d/%d" % [_count, _contents.size()],
		HORIZONTAL_ALIGNMENT_CENTER, 26, 13, Color("#ffedb0"))
