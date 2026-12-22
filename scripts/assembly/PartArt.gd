extends Control

## Draw from the original atlas and kettle portrait so parts match the helpers.
const Rivet = preload("res://scripts/RivetArtwork.gd")
const KETTLE = preload("res://assets/robot_helper_kettle.png")
# Texture-space cut lines follow the seams of the kettle's articulated pieces.
const CUTS := {
	"head": [380,0, 950,0, 950,398, 906,432, 800,457, 635,467, 492,449, 389,422, 389,338, 411,282, 447,178, 380,126],
	"body": [295,673, 339,668, 402,628, 426,555, 407,494, 362,467, 378,408, 506,448, 670,460, 839,444, 939,408, 980,478, 987,560, 1020,683, 1000,868, 866,956, 766,1004, 651,1028, 499,1004, 353,915, 300,875],
	"left_hand": [1,625, 212,604, 263,574, 297,576, 326,602, 326,630, 286,690, 287,734, 301,805, 289,938, 1,938],
	"right_hand": [999,631, 1040,584, 1130,610, 1285,624, 1285,900, 1021,900, 1021,718, 1002,676],
	"left_foot": [280,975, 409,975, 422,964, 469,987, 527,1006, 568,1059, 586,1101, 586,1193, 280,1193],
	"right_foot": [666,1043, 721,1022, 754,1014, 803,994, 862,966, 915,977, 1003,1065, 1003,1190, 666,1190],
	"engine": [195,127, 451,127, 438,222, 413,249, 407,294, 392,343, 386,412, 325,431, 252,431]
}

var part := "":
	set(value):
		part = value
		queue_redraw()

static func gear() -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = Rivet.PARTS
	texture.region = Rivet.GEAR
	return texture

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	if part.is_empty():
		return
	var slot := part.get_slice("/", 1)
	var factor := minf(size.x, size.y) / 100.0
	draw_set_transform(size / 2, 0, Vector2.ONE * factor)
	if part.begins_with("kettle/"):
		_kettle(slot)
	else:
		_rivet(slot)

func _kettle(slot: String) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var coords: Array = CUTS[slot]
	var bounds := Rect2(coords[0], coords[1], 0, 0)
	for i in range(0, coords.size(), 2):
		var point := Vector2(coords[i], coords[i+1])
		bounds = bounds.expand(point)
		points.append(point)
		uv.append(point / KETTLE.get_size())
	var fit := 105.0 / maxf(bounds.size.x, bounds.size.y)
	for i in points.size():
		points[i] = (points[i] - bounds.get_center()) * fit
	draw_colored_polygon(points, Color.WHITE, uv, KETTLE)
	if slot == "engine":
		draw_texture_rect_region(Rivet.PARTS, Rect2(-10, 0, 48, 48), Rivet.GEAR)

func _rivet(slot: String) -> void:
	match slot:
		"head":
			draw_texture_rect_region(Rivet.PARTS, Rect2(-49,-39,98,78), Rivet.HEAD)
			for x in [-5, 23]:
				draw_circle(Vector2(x,7), 10, Color("#fff3d6"), true, -1, true)
				draw_circle(Vector2(x+3,7), 6, Rivet.INK, true, -1, true)
				draw_circle(Vector2(x+1,4), 1.8, Color.WHITE)
			draw_arc(Vector2(9,13), 7, 0.3, PI-0.3, 18, Rivet.INK, 3.5, true)
		"body":
			draw_texture_rect_region(Rivet.PARTS, Rect2(-49,-43,98,86), Rivet.BOILER)
			draw_line(Vector2(12,3), Vector2(24,-12), Rivet.INK, 3, true)
			draw_circle(Vector2(14,0), 3, Color.GOLD)
		"left_hand":
			draw_texture_rect_region(Rivet.PARTS, Rect2(-44,-35,88,71), Rivet.BASKET)
		"right_hand":
			draw_texture_rect_region(Rivet.PARTS, Rect2(-50,-13,50,26), Rect2(1182,565,200,180))
			draw_texture_rect_region(Rivet.PARTS, Rect2(-22,-38,72,76), Rect2(1638,521,243,263))
		"left_foot", "right_foot":
			var width := -90 if slot == "left_foot" else 90
			draw_texture_rect_region(Rivet.PARTS, Rect2(-45,-38,width,76), Rivet.BOOT)
		"engine":
			draw_texture_rect_region(Rivet.PARTS, Rect2(-40,-48,54,91), Rivet.STACK)
			draw_texture_rect_region(Rivet.PARTS, Rect2(-12,-11,60,60), Rivet.GEAR)
