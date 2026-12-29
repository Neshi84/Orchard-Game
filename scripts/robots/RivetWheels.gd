extends RefCounted

## The sidewall turns in axle space before projection. The mudguard stays on the chassis.
const ATLAS = preload("res://assets/rivet_wheels.png")
const FACE := Rect2(89, 12, 904, 904)
const FENDER := Rect2(48, 949, 980, 462)
const RADIUS := 25.0
const WIDTH := 14.0
const PROJECTION := Vector2(0.65, 1.0)
const LUG_COUNT := 13


static func draw_tire(canvas: CanvasItem, axle: Vector2, angle: float, near: bool) -> void:
	var tint := Color.WHITE if near else Color("#9f948f")
	var rim := Rect2(-26, -26, 52, 52)
	var face := Transform2D(0.0, PROJECTION, 0.0, axle) * Transform2D(angle, Vector2.ZERO)
	var back := face
	back.origin.x += WIDTH
	canvas.draw_set_transform_matrix(back)
	canvas.draw_texture_rect_region(ATLAS, rim, FACE, tint * Color("#766963"))
	canvas.draw_set_transform(axle)
	canvas.draw_rect(Rect2(0, -24, WIDTH, 48), Color("#302120") * tint)
	_draw_tread(canvas, axle, angle, tint)
	canvas.draw_set_transform_matrix(face)
	canvas.draw_texture_rect_region(ATLAS, rim, FACE, tint)
	if near:
		canvas.draw_set_transform(axle)
		canvas.draw_texture_rect_region(ATLAS, Rect2(-19, -33, 51, 21), FENDER)
	canvas.draw_set_transform(Vector2.ZERO)


static func _draw_tread(canvas: CanvasItem, axle: Vector2, angle: float, tint: Color) -> void:
	# Join matching lugs across the visible half of the tire. Foreshorten
	# each chevron as it rolls under the contact patch or the fender.
	var lines := PackedVector2Array()
	var highlights := PackedColorArray()
	for i in LUG_COUNT:
		var radial := Vector2.from_angle(angle - 0.085 + TAU * i / LUG_COUNT)
		if radial.x <= 0.0:
			continue
		var start := radial * PROJECTION * Vector2(24, 22)
		var middle := start + Vector2(WIDTH * 0.5, 3.5 * radial.x)
		lines.append_array([start, middle, middle, start + Vector2(WIDTH - 1.5, 0)])
		var glint := Color("#a48d76", smoothstep(0.0, 0.65, radial.x)) * tint
		highlights.append(glint)
		highlights.append(glint)
	canvas.draw_multiline(lines, Color("#2a1d19") * tint, 6.0, true)
	canvas.draw_multiline(lines, Color("#655650") * tint, 4.0, true)
	canvas.draw_set_transform(axle + Vector2.UP)
	canvas.draw_multiline_colors(lines, highlights, 1.0, true)
