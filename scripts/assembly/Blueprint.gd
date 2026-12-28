extends Control

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Art = preload("res://scripts/assembly/PartArt.gd")
const Slot = preload("res://scripts/assembly/PartSlot.gd")
const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")

var sockets := {}
var model := ""
var portrait: Node2D
var preview_width := 0.0
var _flash := 0.0
var _gear := TextureRect.new()

func _ready() -> void:
	visibility_changed.connect(_update_portrait_processing)
	size = Vector2(636,476)
	_gear.visible = preview_width == 0
	_gear.texture = Art.gear()
	_gear.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gear.size = Vector2(72,72)
	_gear.position = Vector2(490,49)
	_gear.pivot_offset = _gear.size / 2
	_gear.modulate.a = 0.42
	_gear.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_gear)

func show_robot(which: String) -> void:
	if portrait:
		portrait.hide()
		portrait.queue_free()
	for slot in sockets.values():
		slot.hide()
		slot.queue_free()
	sockets.clear()
	model = which
	# Reuse the actual animated rig without letting the preview forage.
	portrait = Catalog.MODELS[model].scene.instantiate()
	portrait.get_node("ClickArea").mouse_filter = MOUSE_FILTER_IGNORE
	# Leave a layer between the boiler and blueprint for the far arm.
	portrait.z_index = 1
	portrait.position = Vector2(318,410)
	portrait.scale = Vector2.ONE * 2.1
	add_child(portrait)
	portrait.set_physics_process(false)
	_update_portrait_processing()

func _update_portrait_processing() -> void:
	if is_instance_valid(portrait):
		portrait.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED

func select(which: String, state: Progress) -> void:
	show_robot(which)
	portrait.modulate = Color(0.48,0.87,1,0.22)
	for id in Catalog.parts(model):
		var slot := Slot.new()
		slot.z_index = portrait.z_index
		slot.setup(state.inventory, -1, id)
		slot.position = Catalog.MODELS[model].recipe[id.get_slice("/",1)] - slot.size / 2
		add_child(slot)
		sockets[id] = slot
	queue_redraw()

func power_up() -> void:
	var motion := create_tween().set_parallel()
	_gear.modulate.a = 1.0
	motion.tween_property(_gear, "rotation", _gear.rotation + TAU * 2, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var i := 0
	for id in sockets:
		var slot: Control = sockets[id]
		var center := slot.position + slot.size / 2
		var destination := size / 2 + (center - size / 2) * 0.54
		var delay := i * 0.085
		slot.pivot_offset = slot.size / 2
		motion.tween_property(slot, "position", destination - slot.size / 2, 0.31).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		motion.tween_property(slot, "scale", Vector2.ONE * 0.62, 0.31).set_delay(delay)
		motion.tween_property(slot, "modulate:a", 0.0, 0.14).set_delay(delay + 0.25)
		i += 1
	motion.tween_property(portrait, "modulate", Color.WHITE, 0.22).set_delay(0.74)
	motion.tween_property(portrait, "scale", Vector2.ONE * 2.1, 0.48).from(Vector2(1.65,1.36)).set_delay(0.76).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.tween_method(_spark, 0.0, 1.0, 0.8).set_delay(0.76)
	motion.tween_property(_gear, "modulate:a", 0.42, 0.32).set_delay(1.45)
	await motion.finished

func _spark(value: float) -> void:
	_flash = value
	queue_redraw()

func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_rect(area.grow(5), Color("#643618"))
	draw_rect(area.grow(3), Color("#bf8046"))
	draw_rect(area, Color("#103449"))
	for x in range(0,int(size.x)+1,24):
		draw_line(Vector2(x,0), Vector2(x,size.y), Color(0.51,0.85,1,0.10))
	for y in range(0,int(size.y)+1,24):
		draw_line(Vector2(0,y), Vector2(size.x,y), Color(0.51,0.85,1,0.10))
	draw_rect(area.grow(-9), Color("#4a8594"), false, 1.5)
	for x in [12, size.x-12]:
		for y in [12, size.y-12]:
			draw_circle(Vector2(x,y), 6, Color("#a86833"), true, -1,true)
			draw_circle(Vector2(x-1,y-1), 4, Color("#ffce7b"), true, -1,true)
	var center_x := preview_width * 0.5 if preview_width else size.x * 0.5
	if preview_width:
		draw_line(Vector2(preview_width, 10), Vector2(preview_width, size.y - 10), Color("#4a8594"), 2)
	for r in [160,172]:
		draw_arc(Vector2(center_x,size.y / 2), r, 0, TAU, 96, Color(0.56,0.94,1,0.33), 1.4, true)
	for slot in sockets.values():
		draw_dashed_line(size/2, slot.position + slot.size/2, Color("#6193a2"), 2, 6)
	if _flash > 0.0 and _flash < 1.0:
		for i in 36:
			var ray := Vector2.from_angle(TAU * i / 36)
			var center := size / 2 + ray * (100 + _flash * (80 + i % 4 * 10))
			var length := (6.0 + i % 5 * 3) * sin(PI * _flash)
			draw_line(center - ray * length, center + ray * length, Color("#ffe69b"), 3.0, true)
