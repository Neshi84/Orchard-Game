extends Control

const Rivet = preload("res://scripts/RivetArtwork.gd")
const Attachments = preload("res://scripts/assembly/AttachmentCatalog.gd")

const KETTLE = preload("res://assets/robot_helper_kettle.png")
const CUTS := {
	"left_hand": [1,625, 183,627, 225,585, 228,540, 252,492, 287,464, 333,456, 377,470, 405,501, 423,548, 422,590, 403,630, 371,656, 332,668, 301,665, 282,684, 290,735, 301,805, 289,938, 1,938],
	"right_hand": [999,631, 1040,584, 1130,610, 1285,624, 1285,900, 1021,900, 1021,718, 1002,676],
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
	if Attachments.is_reward(part):
		var region: Rect2 = Attachments.ITEMS[slot].icon
		var fit := region.size * (96.0 / maxf(region.size.x, region.size.y))
		draw_texture_rect_region(Rivet.PARTS, Rect2(-fit * 0.5, fit), region)
	else:
		_rivet(slot)

func _ground_arm(slot: String) -> void:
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
		"left_hand", "right_hand":
			_ground_arm(slot)
		"left_foot", "right_foot":
			var width := -90 if slot == "left_foot" else 90
			draw_texture_rect_region(Rivet.PARTS, Rect2(-45,-38,width,76), Rivet.BOOT)
		"engine":
			draw_texture_rect_region(Rivet.PARTS, Rect2(-40,-48,54,91), Rivet.STACK)
			draw_texture_rect_region(Rivet.PARTS, Rect2(-12,-11,60,60), Rivet.GEAR)
