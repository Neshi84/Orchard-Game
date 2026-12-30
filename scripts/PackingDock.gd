extends Node2D

## Count physical placements independently of sellable stock. A full crate
## leaves with the truck, but nothing on the truck owns or spends inventory.
signal available
signal placed(full: bool)
signal dispatched(truck: Node2D)

const Forklift = preload("res://scripts/robots/Forklift.gd")
const Warehouse = preload("res://scripts/Warehouse.gd")
const CAPACITY := 12

var packed := 0
var busy := false
var crate: Case
var forklift: Forklift
var _warehouse: Warehouse


func setup(count: int, warehouse: Warehouse) -> void:
	_warehouse = warehouse
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_new_crate(clampi(count, 0, CAPACITY))
	if packed == CAPACITY:
		_call_forklift()


func opening() -> Vector2:
	return to_global(Vector2(0, -69))


func _draw() -> void:
	# Feet leave clearance for the tines under the crate.
	for x in [-43, 43]:
		draw_texture_rect_region(Case.SHEET, Rect2(x - 12, -3, 24, 13), Rect2(1034, 712, 155, 108))
		draw_line(Vector2(x - 12, 0), Vector2(x + 12, 0), Color("#451e0e"), 4)
		draw_line(Vector2(x - 12, 9), Vector2(x + 12, 9), Color("#451e0e"), 3)


func place(bottle: Area2D) -> void:
	# The boards mask the last few pixels of glass as the fingers release.
	bottle.reparent(self)
	var drop := bottle.create_tween()
	drop.tween_property(bottle, "position:y", 16.0, 0.12).as_relative().set_trans(Tween.TRANS_QUAD)
	drop.tween_callback(bottle.queue_free)
	packed += 1
	crate.update_count(packed)
	var settle := crate.create_tween().set_trans(Tween.TRANS_SINE)
	settle.tween_interval(0.07)
	settle.tween_property(crate, "position:y", 3.0, 0.07)
	settle.tween_property(crate, "position:y", 0.0, 0.13)
	placed.emit(packed == CAPACITY)
	if packed == CAPACITY:
		_call_forklift()
	bottle.collected.emit()


func _call_forklift() -> void:
	busy = true
	forklift = Forklift.new()
	add_child(forklift)
	forklift.dock_clear.connect(_exchange, CONNECT_ONE_SHOT)
	forklift.collect(crate, _warehouse)
	dispatched.emit(forklift)


func _new_crate(count: int) -> void:
	packed = count
	crate = Case.new()
	add_child(crate)
	crate.update_count(count)


func _exchange() -> void:
	_new_crate(0)
	crate.position.y = 15
	crate.modulate.a = 0.0
	var swap := crate.create_tween()
	swap.tween_property(crate, "position:y", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	swap.parallel().tween_property(crate, "modulate:a", 1.0, 0.16)
	swap.tween_callback(_ready_for_pickup)


func _ready_for_pickup() -> void:
	busy = false
	available.emit()


class Case:
	extends Node2D
	const SHEET := preload("res://assets/forklift.png")
	const BACK := Rect2(949, 660, 550, 46)
	const FRONT := Rect2(949, 706, 550, 246)
	var _face := Node2D.new()
	var _plate := StyleBoxFlat.new()
	var _count: int

	func _ready() -> void:
		_plate.set_corner_radius_all(7)
		_plate.set_border_width_all(2)
		_plate.border_color = Color("#ffca66")
		_plate.shadow_color = Color("#341407")
		_plate.shadow_size = 3
		_face.z_index = 3
		add_child(_face)
		_face.draw.connect(_draw_face)

	func update_count(count: int) -> void:
		_count = count
		_face.queue_redraw()

	func _draw() -> void:
		draw_texture_rect_region(SHEET, Rect2(-60, -77, 120, 12), BACK)
		draw_rect(Rect2(-40, -66, 80, 4), Color("#361609"))

	func _draw_face() -> void:
		_face.draw_texture_rect_region(SHEET, Rect2(-60, -65, 120, 65), FRONT)
		_plate.bg_color = Color("#236240") if _count == CAPACITY else Color("#4b2616")
		_face.draw_style_box(_plate, Rect2(-33, -47, 66, 28))
		var text := "%d/%d" % [_count, CAPACITY]
		_face.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * 0.5)
		_face.draw_string(
			ThemeDB.fallback_font, Vector2(-58, -54), text, HORIZONTAL_ALIGNMENT_CENTER, 116, 34, Color("#fff3d5")
		)
