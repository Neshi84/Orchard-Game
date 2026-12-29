extends RefCounted

## Work assignments are keyed by model and build number, independent of spawn order.
const FRUITS = preload("res://scripts/OrchardOrder.gd").FRUITS
const ICONS = preload("res://scripts/FruitLabel.gd").FRUIT_TEXTURES
const AREAS := ["All areas", "Left orchard", "Middle orchard", "Right orchard"]
const MODES := ["Free harvest", "Apple", "Plum", "Pear"]
# Keep saved pin IDs. Mode 0 was the retired per-helper order setting.
enum { FREE = 1, APPLE, PLUM, PEAR }

var game
var jobs := {}
var gear := preload("res://scripts/assembly/RobotGear.gd").new()
var _counts := {}
var _delay := 0.0

func register(robot, model: String) -> void:
	var index: int = _counts.get(model, 0) + 1
	_counts[model] = index
	var id := "%s %d" % [model.capitalize(), index]
	robot.set_meta("crew_id", id)
	gear.register(robot, model)
	jobs[id] = {"mode": FREE, "area": 0}
	var badge := PanelContainer.new()
	badge.name = "TaskBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 3
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#fff1c9")
	style.set_corner_radius_all(16)
	style.set_border_width_all(2)
	style.border_color = Color("#905123")
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	badge.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.name = "Status"
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color("#512913"))
	badge.add_child(label)
	robot.add_child(badge)
	badge.hide()
	var area: Control = robot.get_node("ClickArea")
	area.item_rect_changed.connect(func(): badge.position.y = area.offset_top - 38)

func job(robot) -> Dictionary:
	return jobs[robot.get_meta("crew_id")]

func covers(tree: Node2D, robot) -> bool:
	var area: int = job(robot).area
	return area == 0 or floori(tree.global_position.x / game.WORLD_TILE_WIDTH) + 2 == area

func restore_job(id: String, saved: Dictionary) -> void:
	jobs[id] = {"mode": clampi(saved.mode, FREE, PEAR), "area": saved.area}

func assign(robot, mode: int, area: int) -> void:
	var entry := job(robot)
	entry.mode = mode
	entry.area = area
	refresh()
	game.request_save()

func tick(delta: float) -> void:
	_delay -= delta
	if _delay <= 0:
		_delay = 0.3
		refresh()

func underway(kind: StringName) -> int:
	var count: int = game.still.pending_units(kind)
	for load in game.pip.deliveries():
		if load.kind == kind:
			count += 1
	for barrel in game.barrels:
		if barrel.current_amount == barrel.capacity and barrel._batch_fruit_kind == kind:
			count += 1
	return count

func _grows_here(robot, kind: StringName) -> bool:
	for tree in game.trees:
		if tree.get_meta("variety") == kind and tree.sapling_kind == &"" and covers(tree, robot):
			return true
	return false

func refresh() -> void:
	if game.current_order:
		var missing := PackedStringArray()
		var total := 0
		for kind in game.current_order.needs:
			var left: int = game.current_order.needs[kind] - game.bottle_counts[kind]
			total += mini(maxi(0, left), underway(kind))
			if left > 0:
				missing.append(String(kind))
		var detail := "Ready to ship" if missing.is_empty() else "%d underway" % total
		if total == 0 and not missing.is_empty():
			detail = "Need " + ", ".join(missing)
		game.order_scroll.show_progress(detail)
	for robot in game._helpers:
		var entry := job(robot)
		var kind: StringName = FRUITS[entry.mode - APPLE] if entry.mode >= APPLE else &""
		if robot.selected_fruit != kind:
			robot._on_fruit_selected(kind)
		var status := "Free harvest"
		if robot._busy or is_instance_valid(robot._target):
			status = "Harvesting %s" % (String(kind) if kind != &"" else "fruit")
		elif not robot.has_room.call(kind):
			status = "Waiting for hopper capacity"
		elif kind != &"":
			if not _grows_here(robot, kind):
				status = "No %s tree" % kind
			else:
				status = "Waiting for %s" % kind
			status = "◆ " + status
		elif not game.trees.any(func(t): return covers(t, robot) and t.sapling_kind == &""):
			status = "No mature trees"
		elif not is_instance_valid(robot._target):
			status = "Waiting for fruit"
		var badge: PanelContainer = robot.get_node("TaskBadge")
		var label: Label = badge.get_node("Status")
		var area: Control = robot.get_node("ClickArea")
		if label.text != status:
			label.text = status
			badge.reset_size()
		badge.position = Vector2(-badge.size.x * 0.5, area.offset_top - 38)
		badge.visible = (
			entry.mode >= APPLE or status.begins_with("No ")
			or area.get_global_rect().has_point(robot.get_global_mouse_position())
		)
		area.tooltip_text = "%s  •  %s\nClick to manage" % [gear.display_name(robot), status]
