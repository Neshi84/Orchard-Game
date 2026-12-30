extends Node2D

## The motion shader samples the same atlas as these retained drawing commands.
## Only a change in the number of sections needs a new draw list.
const PARTS = preload("res://assets/bottling_station.png")
const FOOT := Rect2(1250, 480, 226, 199)
const HUB := Rect2(1137, 106, 281, 281)
const RAIL := Rect2(787, 532, 192, 108)
const CAP := 36.0
const SECTION := 32.0
const INK := Color("#321609")
const STEEL := Color("#244057")

var sections := 3:
	set(value):
		sections = value
		queue_redraw()


func length_px() -> float:
	return 2 * CAP + sections * SECTION


func _draw() -> void:
	var length := length_px()
	# Steel rail and feet form one base with the cooler and the orange arch.
	draw_rect(Rect2(-162, 70, 181, 12), INK)
	draw_rect(Rect2(-160, 71, 177, 9), STEEL)
	draw_line(Vector2(-157, 73), Vector2(6, 73), Color("#60819a"), 2)
	for x in [-139, -17]:
		_foot(x, 74)
	_foot(length - 31, 83)
	for i in range(5, sections, 5):
		_foot(CAP + i * SECTION, 81)

	# The repeated plates and circular ends keep a fixed aspect ratio.
	var left := CAP / 2
	var right := length - left
	draw_line(Vector2(left, 65), Vector2(right, 65), INK, 47, true)
	draw_line(Vector2(left, 71), Vector2(right, 71), STEEL, 31, true)
	draw_line(Vector2(left, 83), Vector2(right, 83), Color("#51738c"), 2, true)
	for x in [left, right]:
		draw_circle(Vector2(x, 70), 18.5, INK, true, -1, true)
		draw_circle(Vector2(x, 60), 18.5, INK, true, -1, true)
		draw_circle(Vector2(x, 60), 16.5, Color("#504854"), true, -1, true)
	# Top strip uses a 1:1 source window. The shader repeats individual slats.
	var tread := Rect2(0, 0, right - left, 16)
	draw_texture_rect_region(PARTS, Rect2(left, 41, tread.size.x, 16), tread)
	for i in sections + 1:
		var x := left + 2 + i * SECTION
		draw_texture_rect_region(PARTS, Rect2(x, 60, SECTION, 18), RAIL)
	for x in [left, right]:
		draw_texture_rect_region(PARTS, Rect2(x - 18, 52, 36, 36), HUB)
	draw_texture_rect_region(PARTS, Rect2(length / 2 - 12, 58, 24, 24), HUB)


func _foot(x: float, top: float) -> void:
	var size := FOOT.size * ((136 - top) / FOOT.size.y)
	draw_texture_rect_region(PARTS, Rect2(x - size.x / 2, top, size.x, size.y), FOOT)
