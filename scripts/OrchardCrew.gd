extends RefCounted

## Work assignments are keyed by model and build number, independent of spawn order.
const FRUITS = preload("res://scripts/OrchardOrder.gd").FRUITS
const Fruit = preload("res://scripts/Fruit.gd")
const ICONS = preload("res://scripts/FruitLabel.gd").FRUIT_TEXTURES
const AREAS := ["All areas", "Left orchard", "Middle orchard", "Right orchard"]
const MODES := ["Follow order", "Free harvest", "Apple", "Plum", "Pear"]
enum { FOLLOW, FREE, APPLE, PLUM, PEAR }

var game
var following := true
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
	jobs[id] = {"mode": FOLLOW if following else FREE, "area": 0}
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

func job(robot) -> Dictionary:
	return jobs[robot.get_meta("crew_id")]

func covers(tree: Node2D, robot) -> bool:
	var area: int = job(robot).area
	return area == 0 or floori(tree.global_position.x / game.WORLD_TILE_WIDTH) + 2 == area

func set_follow(enabled: bool) -> void:
	following = enabled
	for entry in jobs.values():
		if entry.mode < APPLE:
			entry.mode = FOLLOW if enabled else FREE
	refresh()
	game.request_save()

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

func _tasks() -> Array:
	var work := []
	if game.current_order:
		for kind in game.current_order.needs:
			var missing: int = game.current_order.needs[kind] - game.bottle_counts[kind] - underway(kind)
			if missing > 0:
				work.append(kind)
	# Prefer the closest regular batch to completion. Equal fills keep
	# the customer's order, so an empty rack has a stable first choice.
	if work.size() > 1:
		var amounts := {}
		for kind in work:
			var barrel = game._best_barrel(kind)
			amounts[kind] = barrel.current_amount if barrel else 0
		work.sort_custom(func(a, b): return amounts[a] > amounts[b])
	if work.is_empty():
		for kind in FRUITS:
			if game.workshop.special.wants(kind):
				work.append(kind)
	return work

func _can_harvest_now(robot, kind: StringName) -> bool:
	var ground: bool = robot.get_meta("model") == "kettle"
	for tree in game.trees:
		if tree.get_meta("variety") != kind or not covers(tree, robot):
			continue
		for fruit in tree.active_fruits:
			var ready: bool = fruit.is_on_ground() if ground else fruit.state == Fruit.State.RIPE
			if ready and not game._claimed_by_other(fruit, robot):
				return true
	return false

func _pick(robot, tasks: Array, assigned: Dictionary) -> StringName:
	var mode: int = job(robot).mode
	if mode >= APPLE:
		return FRUITS[mode - APPLE]
	if mode == FREE or tasks.is_empty():
		return &""
	# Let a helper finish a valid claim instead of resetting its reach
	# every time a teammate changes the order of the partial batches.
	if is_instance_valid(robot._target) and robot.selected_fruit in tasks \
			and game._has_room_for(robot.selected_fruit) and covers(robot._target.get_parent(), robot):
		return robot.selected_fruit
	var preferred := &""
	var available := &""
	for kind in tasks:
		if not game._has_room_for(kind) or not _grows_here(robot, kind):
			continue
		if preferred == &"" or assigned.get(kind, 0) < assigned.get(preferred, 0):
			preferred = kind
		if tasks.size() > 1 and _can_harvest_now(robot, kind):
			if available == &"" or assigned.get(kind, 0) < assigned.get(available, 0):
				available = kind
	if preferred != &"":
		return available if available != &"" else preferred
	# Never strand the crew behind three mismatched partial batches.
	var fullest := 0
	var fallback := &""
	for barrel in game.barrels:
		if barrel.current_amount > fullest and barrel.current_amount < barrel.capacity \
				and _grows_here(robot, barrel._batch_fruit_kind):
			fullest = barrel.current_amount
			fallback = barrel._batch_fruit_kind
	return fallback

func _grows_here(robot, kind: StringName) -> bool:
	for tree in game.trees:
		if tree.get_meta("variety") == kind and tree.sapling_kind == &"" and covers(tree, robot):
			return true
	return false

func refresh() -> void:
	var tasks := _tasks()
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
	# Count each model separately. The first picker and collector share
	# a priority, while additional pairs can cover another variety.
	var assignments := {}
	for robot in game._helpers:
		var entry := job(robot)
		var model: String = robot.get_meta("model")
		if not assignments.has(model):
			assignments[model] = {}
		var assigned: Dictionary = assignments[model]
		var kind := _pick(robot, tasks, assigned)
		if entry.mode == FOLLOW:
			assigned[kind] = assigned.get(kind, 0) + 1
		if robot.selected_fruit != kind:
			robot._on_fruit_selected(kind)
		var status := "Free harvest"
		if kind != &"":
			var fruit := String(kind).capitalize()
			if not _grows_here(robot, kind):
				status = "No %s tree" % kind
			elif not game._has_room_for(kind):
				status = "Storage full"
			elif entry.mode == FOLLOW and kind not in tasks:
				status = "Finishing %s" % kind
			elif is_instance_valid(robot._target):
				status = "Picking %s" % kind
			else:
				status = "Waiting for %s" % kind
			if entry.mode >= APPLE:
				status = "◆ " + status
		elif not game.trees.any(func(t): return covers(t, robot) and t.sapling_kind == &""):
			status = "No mature trees"
		elif not FRUITS.any(game._has_room_for):
			status = "Storage full"
		elif not is_instance_valid(robot._target):
			status = "Waiting for fruit"
		var badge: PanelContainer = robot.get_node("TaskBadge")
		var label: Label = badge.get_node("Status")
		label.text = status
		badge.reset_size()
		badge.position = Vector2(-badge.size.x * 0.5, -193)
		badge.visible = entry.mode >= APPLE or status.begins_with("Finishing") or status.begins_with("No ") or robot.get_node("ClickArea").get_global_rect().has_point(robot.get_global_mouse_position())
		robot.get_node("ClickArea").tooltip_text = "%s  •  %s\nClick to manage" % [gear.display_name(robot), status]
