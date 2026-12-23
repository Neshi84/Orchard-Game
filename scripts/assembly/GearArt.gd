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
var kind: String
var travel := 0.0
var clock := 0.0
var charge := 0.0
var grip := 0.0
var suction := 0.0
var depth := 0.0
var mouth := Vector2(50, 26)

func _init(item: String) -> void:
	kind = item
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if kind in ["twin", "experimental", "vacuum"]:
		clock += delta
		queue_redraw()

func roll(distance: float) -> void:
	travel += distance
	queue_redraw()

func _draw() -> void:
	match kind:
		"tracks": _tracks()
		"twin": _cylinders()
		"experimental": _coil()
		"vacuum": _hose()
		"shaker": _clamp()

func _pin(point: Vector2, radius: float) -> void:
	draw_circle(point, radius, INK, true, -1, true)
	draw_circle(point, radius * 0.75, GOLD, true, -1, true)
	draw_circle(point - Vector2.ONE * radius * 0.17, radius * 0.43, LIGHT, true, -1, true)

func _tracks() -> void:
	var a := Vector2(-34, 0)
	var b := Vector2(34, 0)
	for band in [[INK, 36], [Color("#554344"), 32], [INK, 26], [RUST, 23], [GOLD, 19]]:
		draw_line(a, b, band[0], band[1], true)
		for point in [a, b]:
			draw_circle(point, band[1] * 0.5, band[0], true, -1, true)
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
	for i in range(-2, 3):
		var radius := 12.0 if i % 2 == 0 else 7.3
		draw_set_transform(Vector2(i * 17, 0), travel / radius * (1 if i % 2 == 0 else -1))
		draw_circle(Vector2.ZERO, radius, DARK, true, -1, true)
		draw_texture_rect_region(ATLAS, Rect2(-radius, -radius, radius*2, radius*2), GEAR)
		_pin(Vector2.ZERO, radius * 0.36)

# Rounded brass collars with a rolled lip.
func _collar(y: float, width: float) -> void:
	var a := Vector2(-width, y)
	var b := Vector2(width, y)
	draw_line(a, b, INK, 8.0, true)
	draw_line(a + Vector2.RIGHT, b + Vector2.LEFT, RUST, 5.5, true)
	draw_line(a + Vector2(1, -1), b + Vector2(-1, -1), GOLD, 3.5, true)
	draw_line(a + Vector2(2, -1.5), Vector2(1, y-1.5), LIGHT, 1.5, true)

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
	draw_set_transform(Vector2(0, 13), clock * 3.2)
	draw_texture_rect_region(ATLAS, Rect2(-12,-12,24,24), GEAR)
	_pin(Vector2.ZERO, 4.1)

func _coil() -> void:
	# A glass accumulator with a brass cage and a crackling coil inside.
	var light := 0.5 + 0.5 * sin(clock * 5.0)
	var glow := Color("#45eeff").lerp(Color("#fff89c"), charge)
	var cap := Vector2(0, -25)
	for i in 4:
		draw_circle(cap, 13 + i * 4 + charge * 7, Color(glow, 0.06 + 0.09 * charge), true, -1, true)
	draw_rect(Rect2(-12, -17, 24, 37), INK)
	draw_rect(Rect2(-10, -16, 20, 31), Color("#232258"))
	draw_rect(Rect2(-8, -15, 16, 29), Color("#276485").lerp(glow, charge * 0.68))
	draw_line(Vector2(-7,-13), Vector2(-7,10), Color("#aafaff"), 1.8, true)
	var arc := PackedVector2Array()
	for i in 8:
		arc.append(Vector2(sin(clock * 19 + i * 2.6) * (4.0 + charge * 2.0), -14 + i * 4.0))
	draw_polyline(arc, glow, 4.0 + light, true)
	draw_polyline(arc, Color.WHITE, 1.5, true)
	for i in 3:
		var a := Vector2(-13, -4 + 8 * i)
		var b := a + Vector2(26, -6)
		draw_line(a, b, INK, 5, true)
		draw_line(a, b, GOLD, 3, true)
		draw_line(a, a.lerp(b, 0.5), LIGHT, 1.3, true)
	_collar(-16, 15)
	_collar(14, 15)
	_pin(cap, 9.5)
	draw_circle(cap, 6, Color("#12365e"), true, -1, true)
	draw_circle(cap, 4 + 1.5 * charge, glow, true, -1, true)
	draw_circle(cap - Vector2(1.5,2), 1.8, Color.WHITE, true, -1, true)
	if charge > 0.01:
		for i in 5:
			var ray := Vector2.from_angle(0.75 * i - 3.05)
			draw_line(cap + ray * 11, cap + ray * (15 + 7 * absf(sin(clock*19 + i))), Color(glow, charge), 2, true)
	draw_set_transform(Vector2(0,19), clock * 3.2)
	draw_texture_rect_region(ATLAS, Rect2(-10,-10,20,20), GEAR)
	_pin(Vector2.ZERO, 3.8)

func _hose() -> void:
	# The last section of the hose follows the bell as it dips and inhales.
	var angle := 0.67 + 0.28 * suction + 0.04 * sin(clock * 4)
	mouth = Vector2(49 + 4 * suction, 28 + 13 * suction + 2 * sin(clock * 4))
	# Foreshorten the hose, keeping the bell round when it faces the player.
	var reach := sqrt(maxf(0.0, 1.0 - depth * depth))
	mouth.x *= reach
	mouth.y += 12 * depth
	angle = Vector2(cos(angle) * reach, sin(angle)).angle()
	var end := mouth - Vector2.from_angle(angle) * 25.0
	var points := PackedVector2Array()
	var bend := Vector2(13 * reach, lerpf(4.0, -14.0, reach))
	for i in 13:
		points.append(Vector2.ZERO.bezier_interpolate(bend, end - Vector2(11 * reach,9), end, i / 12.0))
	draw_polyline(points, INK, 15.0, true)
	draw_polyline(points, Color("#746367"), 11.0, true)
	for i in range(1, 12, 2):
		draw_set_transform(points[i], (points[i+1] - points[i-1]).angle())
		draw_rect(Rect2(-1.6,-6,3.2,12), DARK)
		draw_rect(Rect2(-1,-5,1.6,4), Color("#e9be82"))
	draw_set_transform(Vector2.ZERO)
	_pin(Vector2.ZERO, 7.4)
	draw_set_transform(end, angle)
	draw_colored_polygon(PackedVector2Array([Vector2(-4, -7), Vector2(5, -9), Vector2(24, -20), Vector2(24, 20), Vector2(5, 9), Vector2(-4, 7)]), INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-2, -5), Vector2(6, -7), Vector2(23, -17), Vector2(23, 17), Vector2(6, 7), Vector2(-2, 5)]), RUST)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -5), Vector2(6, -7), Vector2(23, -17), Vector2(23, 6), Vector2(0, 3)]), GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(2, -4), Vector2(22, -14), Vector2(22, -8), Vector2(2, -1)]), LIGHT)
	draw_set_transform(end, angle - PI/2)
	_collar(0, 10)
	draw_set_transform(mouth, angle, Vector2(0.45 + 0.49 * maxf(0.0, depth),1))
	for rim in [[22,INK], [20,GOLD], [17,LIGHT], [15,DARK], [12,INK]]:
		draw_circle(Vector2.ZERO, rim[0], rim[1], true, -1, true)
	if suction > 0.0:
		draw_set_transform(mouth, angle)
		for i in 5:
			var t := fmod(clock * 3.4 + i * 0.2, 1.0)
			var pos := Vector2(45 * (1 - t), (i - 2) * (13 - t * 10))
			draw_line(pos, pos + Vector2(9,0), Color(1,0.96,0.74,suction * sin(PI*t)), 1.8, true)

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
