extends Node2D

## The two pads rotate around the wrist, separately from the telescoping arm.
const PARTS := preload("res://assets/rivet.png")
const FINGER := Rect2(1638, 521, 221, 142)
const INK := Color("#371408")
var grip := 0.0

func _draw() -> void:
	for side in [1.0, -1.0]:
		var opening := lerpf(0.46, 0.15, grip)
		draw_set_transform(Vector2.ZERO, -side * opening, Vector2(1, side))
		draw_texture_rect_region(PARTS, Rect2(-5, -26, 42, 27), FINGER)
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2.ZERO, 7.2, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 5.2, Color("#df7b14"), true, -1, true)
	draw_circle(Vector2(-1, -1), 3.4, Color("#ffd567"), true, -1, true)
