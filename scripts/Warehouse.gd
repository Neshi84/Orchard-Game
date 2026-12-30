extends Node2D

## Origin is the centre of the bay at ground level. The door slides behind
## the lintel, in front of the parked truck but behind passing orchard crew.
const FACADE := preload("res://assets/warehouse.png")
const SHADOW := preload("res://assets/ground_shadow.tres")
const ART_SCALE := 0.35
const SILL := Vector2(624, 1170)
const BAY := Rect2(-130, -206, 260, 204)
const DOOR_TIME := 0.62
const INK := Color("#301c18")

var shutter := Node2D.new()
var _steel := GradientTexture2D.new()


func _ready() -> void:
	var opening := Control.new()
	opening.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opening.clip_contents = true
	opening.position = BAY.position
	opening.size = BAY.size
	opening.z_index = 6
	add_child(opening)
	opening.add_child(shutter)
	shutter.draw.connect(_draw_shutter)


func blocks_tree(x: float, clearance: float) -> bool:
	var west := global_position.x - SILL.x * ART_SCALE
	return x > west - clearance and x < west + FACADE.get_width() * ART_SCALE + clearance


func move_door(trip: Tween, opening: bool) -> void:
	var height := -BAY.size.y if opening else 0.0
	trip.tween_property(shutter, "position:y", height, DOOR_TIME).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)


func _draw() -> void:
	draw_texture_rect(SHADOW, Rect2(-226, -19, 480, 38), false)
	draw_set_transform(-SILL * ART_SCALE, 0, Vector2.ONE * ART_SCALE)
	draw_texture(FACADE, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	# Recessed vertical tracks frame the roller door.
	for x in [-129, 129]:
		draw_line(Vector2(x, -205), Vector2(x, -2), INK, 7)
		draw_line(Vector2(x, -200), Vector2(x, -7), Color("#845f47"), 2)


func _draw_shutter() -> void:
	# Paint the enamel slats once. Only the transform changes during a trip.
	_steel.width = 1
	_steel.height = 24
	_steel.fill_to = Vector2.DOWN
	_steel.gradient = Gradient.new()
	_steel.gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 0.84, 1.0])
	_steel.gradient.colors = PackedColorArray(
		[Color("#93c7cf"), Color("#618fa5"), Color("#46758d"), Color("#32546b"), Color("#213242")]
	)
	shutter.draw_rect(Rect2(Vector2.ZERO, BAY.size), INK)
	for row in 8:
		var y := row * 24.0
		shutter.draw_texture_rect(_steel, Rect2(4, y + 1, 252, 22), false)
		for x in [14, 246]:
			var stud := Vector2(x, y + 11)
			shutter.draw_circle(stud, 3, Color("#1d3342"), true, -1, true)
			shutter.draw_circle(stud + Vector2.UP, 1.8, Color("#9cbcc5"), true, -1, true)
	# Brass kick strip and a recessed pull at the foot of the shutter.
	shutter.draw_rect(Rect2(4, 193, 252, 8), Color("#b56126"))
	shutter.draw_rect(Rect2(4, 193, 252, 3), Color("#ffcf60"))
	var handle := StyleBoxFlat.new()
	handle.set_corner_radius_all(6)
	handle.set_border_width_all(3)
	handle.border_color = INK
	handle.bg_color = Color("#ffb536")
	shutter.draw_style_box(handle, Rect2(98, 173, 64, 24))
	shutter.draw_rect(Rect2(109, 182, 42, 6), INK)
