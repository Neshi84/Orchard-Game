extends Node2D

signal landed(at: Vector2)

## Fixed wood, fruit and instrument dial sit behind the animated brasswork.
const Hopper = preload("res://scripts/FruitHopper.gd")
const INK := Color("#351c10")
const STEEL := Color("#58515a")
const BRASS := Color("#dc8b26")
const GOLD := Color("#ffd578")
const WOOD = preload("res://assets/fruit_hopper.png")
var station: Hopper
var _drive := Node2D.new()
var _travel := 0.0
var _flap := 0.0
var _gate: Tween


func _ready() -> void:
	station = get_parent()
	station.ready.connect(_refresh)
	station.changed.connect(_refresh)
	station.transferred.connect(_pulse)
	station.barrel_delivery.connect(send_to_barrel)
	add_child(_drive)
	_drive.draw.connect(_draw_drive)
	set_process(false)


func _refresh() -> void:
	set_process(station.level >= 3 and not station.clock.is_stopped())
	station.get_node("Inspect").tooltip_text = (
		"%s   ·   %d / %d\n%s   ·   Click to inspect"
		% [Hopper.TITLES[station.level - 1], station.stored, station.capacity, station.status()]
	)
	queue_redraw()
	_drive.queue_redraw()


func _process(delta: float) -> void:
	_travel = fposmod(_travel + delta * station.rate * 1.6, TAU)
	if get_viewport_rect().grow(130).has_point(get_global_transform_with_canvas().origin):
		_drive.queue_redraw()


func _pulse(_kind: StringName) -> void:
	if _gate and _gate.is_running():
		_gate.kill()
	_gate = create_tween()
	_gate.tween_method(_open_gate, 0.0, 1.0, 0.09)
	_gate.tween_method(_open_gate, 1.0, 0.0, 0.18)


func _open_gate(value: float) -> void:
	_flap = value
	_drive.queue_redraw()


func send_to_barrel(kind: StringName, end: Vector2) -> void:
	var fruit := Sprite2D.new()
	fruit.texture = Hopper.ICONS[kind]
	fruit.scale = Vector2.ONE * 24 / fruit.texture.get_size().y
	fruit.z_index = 4
	add_child(fruit)
	var start := Vector2(49, -46) if station.level == 4 else Vector2(0, -28)
	var target := to_local(end)
	var arc := func(t: float):
		fruit.position = start.lerp(target, t) + Vector2.UP * (125 * 4 * t * (1.0 - t))
		fruit.rotation = 4.0 * t
		fruit.modulate.a = 1.0 - smoothstep(0.78, 1.0, t)
	var toss := fruit.create_tween()
	toss.tween_method(arc, 0.0, 1.0, 0.38)
	toss.tween_callback(landed.emit.bind(end))
	toss.tween_callback(fruit.queue_free)


func _draw() -> void:
	if not station.is_node_ready():
		return
	_draw_stock()
	var fill := clampf(float(station.stored) / station.capacity, 0.0, 1.0)
	var lamp := Color("#a6d854") if station.stored else Color("#c59767")
	if not station.receipt.is_stopped():
		lamp = Color("#65eced")
	elif station.free_slots <= 0:
		lamp = Color("#ff483a")
	elif station.blocked:
		lamp = Color("#ffb228")
	if station.level >= 2:
		for sign_x in [-1, 1]:
			var a := Vector2(43 * sign_x, -90)
			var b := Vector2(25 * sign_x, -46)
			draw_line(a, b, INK, 10, true)
			draw_line(a, b, STEEL, 7, true)
			draw_line(a + Vector2.LEFT, b + Vector2.LEFT, Color("#b1a8ac"), 1.7, true)
			for p in [a, b]:
				_bolt(self, p, 4)
		var center := Vector2(0, -68 if station.level == 2 else -93)
		draw_circle(center, 15, INK, true, -1, true)
		draw_circle(center, 13, BRASS, true, -1, true)
		draw_circle(center, 10.5, Color("#fff1c7"), true, -1, true)
		for i in 7:
			var v := Vector2.from_angle(PI * (1 + i / 6.0))
			draw_line(center + v * 7, center + v * 10, INK if i < 5 else Color.BROWN, 1.4, true)
		draw_line(center, center + Vector2.from_angle(PI * (1 + fill)) * 8, Color("#c1391b"), 2.1, true)
		draw_circle(center, 2.5, INK)
	else:
		draw_line(Vector2(-23, -67), Vector2(23, -67), INK, 12)
		draw_line(Vector2(-22, -71), Vector2(22, -71), BRASS, 1.6)
		if fill > 0:
			draw_line(Vector2(-21, -66), Vector2(-21 + 42 * fill, -66), lamp, 5)
	var light := Vector2(0, -49) if station.level < 3 else Vector2(-26, -91)
	_bolt(self, light, 7)
	draw_circle(light, 4.6, lamp, true, -1, true)
	draw_circle(light + Vector2(-1.5, -1.5), 1.7, Color("#fffdda"))


func _draw_stock() -> void:
	if station.stored == 0:
		return
	# Keep every present variety visible, even behind a large pile of one kind.
	var pile := []
	var count := mini(9, ceili(9.0 * station.stored / station.capacity))
	for layer in 9:
		for kind in Hopper.KINDS:
			if station.stock[kind] > layer:
				pile.append(kind)
		if pile.size() >= count:
			break
	var slots := [0, -20, 20, -33, 33, -10, 10, -23, 23]
	for i in mini(slots.size(), pile.size()):
		var point := Vector2(slots[i], -113 - 9 * floori(i / 3.0))
		var tex: Texture2D = Hopper.ICONS[pile[i]]
		var size := tex.get_size() * (25.0 / tex.get_height())
		draw_texture_rect(tex, Rect2(point - size * 0.5, size), false)
	# Redraw just the front rail so fruit sits inside the wooden bin.
	var rail := Rect2(100, 294, 925, 99)
	var origin := Vector2(0, -67) - WOOD.get_size() * 0.051
	draw_texture_rect_region(WOOD, Rect2(origin + rail.position * 0.102, rail.size * 0.102), rail)


func _draw_drive() -> void:
	if not station.is_node_ready():
		return
	var y := -33.0 - _flap * 7.0
	_drive.draw_rect(Rect2(-9, y - 4, 18, 7), INK)
	_drive.draw_rect(Rect2(-8, y - 3, 16, 4), BRASS)
	_drive.draw_line(Vector2(-8, y - 3), Vector2(8, y - 3), GOLD, 1.4)
	if station.level < 3:
		return
	for direction in [-1, 1]:
		var p := Vector2(direction * 14, -66)
		_gear(p, direction * _travel + (0.0 if direction == 1 else PI / 10))
		# Two fluted feed rollers rotate toward the central throat.
		var roller := Vector2(direction * 10, -46)
		_drive.draw_rect(Rect2(roller - Vector2(10, 5), Vector2(20, 10)), INK)
		_drive.draw_rect(Rect2(roller - Vector2(9, 3), Vector2(18, 6)), STEEL)
		for i in 3:
			var x := fposmod(i * 6 - direction * _travel * 18 / TAU, 18) - 9
			_drive.draw_line(roller + Vector2(x, -3), roller + Vector2(x, 2), Color("#e8cfac"), 2)
	if station.level == 4:
		_belt()


func _gear(p: Vector2, angle: float) -> void:
	for color in [INK, BRASS]:
		var radius := 13 if color == INK else 11
		_drive.draw_circle(p, radius, color, true, -1, true)
		for i in 10:
			var v := Vector2.from_angle(angle + TAU * i / 10)
			_drive.draw_line(p + v * 9, p + v * (radius + 3), color, 5 if color == INK else 3, true)
	_drive.draw_arc(p, 10, PI, TAU, 16, GOLD, 1.5, true)
	for i in 5:
		_drive.draw_circle(p + Vector2.from_angle(angle + TAU * i / 5) * 7, 2.2, INK, true, -1, true)
	_bolt(_drive, p, 5)


func _belt() -> void:
	var a := Vector2(-27, -21)
	var b := Vector2(48, -36)
	for end in [a, b]:
		_drive.draw_circle(end, 11, INK, true, -1, true)
	_drive.draw_line(a, b, INK, 22, true)
	_drive.draw_line(a, b, STEEL, 17, true)
	_drive.draw_line(a + Vector2.UP * 8, b + Vector2.UP * 8, GOLD, 2, true)
	for i in 10:
		var p := a.lerp(b, fposmod(i * 0.1 + _travel / TAU, 1.0))
		_drive.draw_line(p + Vector2(-1, -6), p + Vector2(1, 6), Color("#c2a28c"), 3, true)
	for end in [a, b]:
		_bolt(_drive, end, 8)


func _bolt(canvas: CanvasItem, p: Vector2, radius: float) -> void:
	canvas.draw_circle(p, radius, INK, true, -1, true)
	canvas.draw_circle(p, radius * 0.78, BRASS, true, -1, true)
	canvas.draw_circle(p + Vector2(-1, -1), radius * 0.44, GOLD, true, -1, true)
