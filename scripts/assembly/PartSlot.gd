extends Control

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Art = preload("res://scripts/assembly/PartArt.gd")
const Inventory = preload("res://scripts/assembly/PartsInventory.gd")
const GOLD := Color("#ffce63")
const CYAN := Color("#87dbe0")

var inventory: Inventory
var cell := -1
var socket := ""
var active_model := ""
var part := ""
var icon := Art.new()
var locked := false
var _frame := StyleBoxFlat.new()

func setup(store: Inventory, index: int, required := "") -> void:
	inventory = store
	cell = index
	socket = required
	size = Vector2(112,112) if cell >= 0 else Vector2(126,112)
	custom_minimum_size = size
	_frame.set_corner_radius_all(12)
	_frame.set_border_width_all(3)
	_frame.shadow_color = Color(0,0,0,0.32)
	_frame.shadow_offset = Vector2(0,3)
	_frame.shadow_size = 2
	add_child(icon)
	icon.size = Vector2.ONE * (66 if cell >= 0 else 72)
	icon.position = (size - icon.size) / 2
	icon.position.y -= 3 if cell >= 0 else 12
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	refresh()

func refresh() -> void:
	if cell >= 0:
		part = inventory.cells[cell]
	else:
		part = socket if inventory.mounted.has(socket) else ""
	icon.part = part if part else socket
	icon.modulate = Color.WHITE if part else Color(0.62,0.94,1.0,0.35)
	tooltip_text = Catalog.describe(icon.part) if icon.part else ""
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if part else CURSOR_ARROW
	queue_redraw()

func _get_drag_data(_point: Vector2) -> Variant:
	if locked or not part:
		return null
	var holder := Control.new()
	var preview := Art.new()
	preview.part = part
	preview.size = Vector2(84,84)
	preview.position = -preview.size / 2
	holder.add_child(preview)
	set_drag_preview(holder)
	return {"inventory": inventory, "part": part}

func _can_drop_data(_point: Vector2, data: Variant) -> bool:
	if locked or not data is Dictionary or data.get("inventory") != inventory:
		return false
	var id: String = data.get("part", "")
	if id == "" or id == part or not inventory.owns(id):
		return false
	if socket:
		return id == socket and not part
	return not part or not inventory.mounted.has(id)

func _drop_data(point: Vector2, data: Variant) -> void:
	if not _can_drop_data(point, data):
		return
	if socket:
		inventory.install(data.part, socket)
	else:
		inventory.store(data.part, cell)

func _gui_input(event: InputEvent) -> void:
	if not locked and part and event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if socket:
			inventory.store(part, inventory.cells.find(""))
		elif part.get_slice("/", 0) == active_model:
			inventory.install(part, part)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN or what == NOTIFICATION_DRAG_END:
		queue_redraw()

func _draw() -> void:
	if not inventory:
		return
	var new_part := inventory.fresh.has(part)
	var active := Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
	var target := _can_drop_data(Vector2.ZERO, get_viewport().gui_get_drag_data())
	_frame.bg_color = Color("#153d50") if socket else Color("#48291e")
	_frame.border_color = CYAN if socket else Color("#ab7042")
	if part:
		_frame.border_color = GOLD if socket or new_part else Color("#cc9458")
	if target:
		_frame.bg_color = Color("#23634f")
		_frame.border_color = Color("#87ffc1")
	elif active and part:
		_frame.border_color = Color("#fff3bc")
	if new_part:
		draw_rect(Rect2(Vector2(-3,-3), size + Vector2(6,6)), Color(1,0.78,0.08,0.3))
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	var font := get_theme_font("font", "Button")
	if socket:
		var caption := Catalog.part_name(socket)
		if socket.ends_with("/engine"):
			caption = "Engine"
		draw_string(font, Vector2(0,99), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, GOLD if part else CYAN)
	elif part:
		var model := part.get_slice("/",0)
		var label: String = Catalog.MODELS[model].name
		var side := part.get_slice("/",1).get_slice("_",0)
		if side in ["left", "right"]:
			label += " · " + side.left(1).to_upper()
		draw_string(font, Vector2(0,100), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Catalog.MODELS[model].accent)
		if new_part:
			draw_rect(Rect2(6,5,39,15), GOLD)
			draw_string(font, Vector2(6,17), "NEW", HORIZONTAL_ALIGNMENT_CENTER, 39, 11, Color("#41210e"))
