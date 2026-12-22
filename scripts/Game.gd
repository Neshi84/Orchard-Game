extends Node2D

## Attach this to your root scene (e.g. Main.tscn).
## Routes fruit to the barrels, keeps bottle totals, and schedules wildlife.

@export var pig_visit_min: float = 18.0
@export var pig_visit_max: float = 34.0
@export var fox_scene: PackedScene
@export var hedgehog_scene: PackedScene
@export_range(1, 99) var platform_cost := 5
@export_range(1, 99) var barrel_cost := 5
@export_range(1, 99) var sapling_cost := 5

const SaplingShop = preload("res://scripts/SaplingShop.gd")
# Neighboring canopies can overlap. Keep the full canopy clear of structures.
const TREE_SPACING := 260.0
const TREE_CLEARANCE := 204.0
@onready var varieties := {&"apple": $Tree, &"plum": $PlumTree, &"pear": $PearTree}

const Order = preload("res://scripts/OrchardOrder.gd")
const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")
const Bench = preload("res://scripts/assembly/AssemblyBench.gd")
const WORLD_TILE_WIDTH := 1920.0
const SHADE = preload("res://assets/ground_shadow.tres")
const CAMERA_SCRIPT := preload("res://scripts/WorldCamera.gd")
const BARREL_SCENE := preload("res://scenes/Barrel.tscn")
const PLATFORM_SCENE := preload("res://scenes/BarrelPlatform.tscn")
const BARRELS_PER_ROW := 3
const MAX_PLATFORMS := 2
const ROW_HEIGHT := 180.0

@onready var trees: Array = [$Tree, $PlumTree, $PearTree]
@onready var barrels: Array = [$Barrel, $Barrel2, $Barrel3]
@onready var platforms: Node2D = $BarrelPlatforms
@onready var buy_button: Button = $BuyBarrel
@onready var buy_price: Label = $BuyBarrel/Price/Amount
@onready var _shop_start_y := buy_button.position.y
@onready var still = $Still
@onready var robot_helper = $RobotHelper
@onready var pip = $Pip
@onready var bottle_crate = $BottleCrate
@onready var pigsty = $Pigsty
@onready var pig = $Pigsty/Pig
@onready var pig_visit_timer: Timer = $PigVisitTimer
@onready var squirrel: Sprite2D = $Squirrel
@onready var squirrel_peek_timer: Timer = $SquirrelPeekTimer
@onready var fox_den = $FoxDen
@onready var fox_landing: Marker2D = $FoxLanding
@onready var fox_visit_timer: Timer = $FoxVisitTimer
@onready var hedgehog_home: Node2D = $HedgehogHome
@onready var hedgehog_visit_timer: Timer = $HedgehogVisitTimer
@onready var gold_count: Label = $UI/GoldNoticeBoard/Total/GoldCount
@onready var order_scroll = $UI/OrderScroll
@onready var order_picker = $UI/OrderPicker

var bottle_counts: Dictionary[StringName, int] = {&"apple": 0, &"plum": 0, &"pear": 0}
var _camera: CAMERA_SCRIPT
var _stills: Array = []
var current_order: Order
var workshop := Progress.new()
var bench := Bench.new()
var _helpers: Array[Node2D] = []
var _fox_trips: Array[String] = []
var rare_saplings := 0
var gold := 0:
	set(value):
		gold = value
		if is_node_ready():
			gold_count.text = str(gold)
			_update_barrel_shop()
			for station in _stills:
				station.set_available_coins(gold)

func _ready() -> void:
	workshop.restore()
	_setup_world_navigation()
	for tree in trees:
		tree.accept_fruit = _route_fruit
	pip.station = still
	for barrel in barrels:
		_connect_barrel(barrel)
	buy_button.pressed.connect(_buy_barrel_upgrade)
	_update_barrel_shop()
	_register_helper(robot_helper, "kettle")
	_register_helper($Rivet, "rivet")
	workshop.assembly.completed.connect(_spawn_helper)
	for model in workshop.assembly.built:
		for i in workshop.assembly.built[model]:
			_spawn_helper(model)
	still.bottle_crate = bottle_crate
	_stills.append(still)
	still.purchase_upgrade = _purchase_upgrade
	still.set_available_coins(gold)
	still.bottle_collected.connect(_on_bottle_collected)
	order_scroll.action.pressed.connect(_ship_order)
	order_picker.chosen.connect(_accept_order)
	pig_visit_timer.timeout.connect(_on_pig_visit_timeout)
	pig.returned.connect(_schedule_pig_visit.unbind(1))
	_schedule_pig_visit()
	squirrel_peek_timer.timeout.connect(_on_squirrel_peek_timeout)
	_schedule_squirrel_peek()
	fox_visit_timer.timeout.connect(_on_fox_visit_timeout)
	_schedule_fox_visit()
	hedgehog_visit_timer.timeout.connect(_on_hedgehog_visit_timeout)
	_schedule_hedgehog_visit()
	if workshop.special.accepted:
		_accept_order(workshop.special.pending)
	else:
		_present_orders()

func _draw() -> void:
	# Contact shadows beneath the fixed equipment and the three ground slots.
	for column in BARRELS_PER_ROW:
		var foot: Vector2 = barrels[column].position + Vector2(-66, 159)
		_shadow(foot, 61)
	_shadow(hedgehog_home.position - Vector2(0, 15), 138)
	_shadow(fox_den.position - Vector2(0, 16), 191)
	_shadow(pip.position + Vector2(0, 198), 31)
	_shadow(still.position + Vector2(-116, 132), 117)
	_shadow(still.position + Vector2(98, 132), 127)
	_shadow(bottle_crate.position + Vector2(0, 32), 73)

func _shadow(foot: Vector2, radius: float) -> void:
	var half := Vector2(radius, clampf(radius * 0.16, 6.0, 13.0))
	draw_texture_rect(SHADE, Rect2(foot - half, half * 2.0), false)

func _register_helper(robot: Node2D, model: String) -> void:
	_helpers.append(robot)
	if Catalog.MODELS[model].role == "ground":
		robot.find_fruit = _find_robot_fruit.bind(robot)
		robot.can_collect = _can_robot_collect.bind(robot)
	else:
		robot.trees = trees
		robot.has_room = _has_room_for
		robot.world_bounds = Vector2(_camera.world_left, _camera.world_right)
		robot.claimed = _claimed_by_other.bind(robot)

func _spawn_helper(model: String) -> void:
	var robot: Node2D = Catalog.MODELS[model].scene.instantiate()
	# Start beside the original pair, then spread further builds into the orchard.
	var index := (_helpers.size() - 2) % 12
	var x := 765.0 if index == 1 else 90.0 - 180.0 * maxi(0, index - 1)
	robot.position = Vector2(x, robot_helper.position.y)
	add_child(robot, true)
	_register_helper(robot, model)

func _claimed_by_other(fruit: Node2D, robot: Node2D) -> bool:
	for other in _helpers:
		if other != robot and other._target == fruit:
			return true
	return false

func _setup_world_navigation() -> void:
	_camera = CAMERA_SCRIPT.new()
	add_child(_camera)
	_camera.target = robot_helper
	_camera.world_left = -WORLD_TILE_WIDTH
	_camera.world_right = WORLD_TILE_WIDTH * 2.0

	var controls := VBoxContainer.new()
	controls.position = Vector2(20, 18)
	controls.add_theme_constant_override("separation", 5)
	$UI.add_child(controls)
	$UI.move_child(controls, $UI/PauseMenu.get_index())
	var help := Label.new()
	help.text = "A / D or arrows to pan   •   Middle drag to pan   •   F to follow robot"
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.03))
	help.add_theme_constant_override("outline_size", 5)
	controls.add_child(help)
	var follow_button := Button.new()
	follow_button.text = "Follow robot (F)"
	follow_button.focus_mode = Control.FOCUS_NONE
	follow_button.pressed.connect(func():
		_camera.follow_target()
	)
	controls.add_child(follow_button)
	var shop := SaplingShop.new()
	$UI.add_child(shop)
	shop.setup(self, controls, _camera)
	if OS.is_debug_build():
		var debug := preload("res://scripts/DebugDialog.gd").new()
		$UI.add_child(debug)
		debug.setup(self, controls, shop)
		debug.add_animal("Pig", preload("res://assets/pig.png"), pig_visit_timer, _on_pig_visit_timeout.bind(true))
		debug.add_animal("Squirrel", squirrel.texture, squirrel_peek_timer, _on_squirrel_peek_timeout.bind(true))
		debug.add_animal("Fox", preload("res://assets/fox.png"), fox_visit_timer, _on_fox_visit_timeout.bind(true))
		debug.add_animal("Hedgehog", preload("res://assets/hedgehog.png"), hedgehog_visit_timer, _on_hedgehog_visit_timeout.bind(true))
	$UI.add_child(bench)
	bench.setup(workshop, controls)
	bench.closed.connect(_after_bench)
	var fertilizer := preload("res://scripts/Fertilizer.gd").new()
	$UI.add_child(fertilizer)
	fertilizer.setup(controls, pigsty, trees, _camera)
	fox_den.setup(controls, _camera)
	fox_den.reward.connect(_receive_find)

func _receive_find(item: String) -> void:
	match item:
		"gold": gold += 5
		"sapling": rare_saplings += 1
		"fertilizer": $UI/Fertilizer.add_bags(1)

func show_orchard() -> void:
	var center := WORLD_TILE_WIDTH * 0.5
	if not is_equal_approx(_camera.position.x, center):
		_camera.pan_to(center)

func planting_error(x: float, sunburst := false) -> String:
	if sunburst and rare_saplings <= 0:
		return "No Sunburst saplings left"
	if not sunburst and gold < sapling_cost:
		return "Not enough gold"
	if x < _camera.world_left + TREE_CLEARANCE or x > _camera.world_right - TREE_CLEARANCE:
		return "Too close to the edge"
	if x < pigsty.position.x + 124.0 + TREE_CLEARANCE:
		return "Too close to the pigsty"
	if x > fox_den.position.x - 200.0 - TREE_CLEARANCE:
		return "Too close to the fox den"
	if absf(x - hedgehog_home.position.x) < TREE_SPACING:
		return "Too close to the hedgehog's stump"
	# Reserve the entire rack and workshop, including future upgrades.
	if x > platforms.position.x - 218.0 - TREE_CLEARANCE and x < bottle_crate.position.x + 67.0 + TREE_CLEARANCE:
		return "Too close to the workshop"
	for tree in trees:
		if absf(tree.position.x - x) < TREE_SPACING:
			return "Too close to another tree"
	return ""

func plant_tree(kind: StringName, x: float, sunburst := false) -> bool:
	if not varieties.has(kind) or (sunburst and kind != &"apple") or not planting_error(x, sunburst).is_empty():
		return false
	var template = varieties[kind]
	var tree = load(template.scene_file_path).instantiate()
	tree.position = Vector2(x, template.position.y)
	tree.scale = template.scale
	tree.z_index = template.z_index
	tree.fruit_scene = template.fruit_scene
	tree.max_fruits = template.max_fruits
	tree.accept_fruit = _route_fruit
	tree.sapling_kind = kind
	tree.sunburst = sunburst
	if sunburst:
		rare_saplings -= 1
	else:
		gold -= sapling_cost
	add_child(tree)
	trees.append(tree)
	trees.sort_custom(func(a, b): return a.position.x < b.position.x)
	return true

func _needs_platform() -> bool:
	return barrels.size() == (platforms.get_child_count() + 1) * BARRELS_PER_ROW

func _connect_barrel(barrel: Area2D) -> void:
	barrel.accept_batch = still.start_distilling
	pip.watch(barrel)

func _update_barrel_shop() -> void:
	var needs_platform := _needs_platform()
	buy_button.visible = not (needs_platform and platforms.get_child_count() >= MAX_PLATFORMS)
	if not buy_button.visible:
		return
	var cost := platform_cost if needs_platform else barrel_cost
	buy_button.position.y = _shop_start_y - platforms.get_child_count() * ROW_HEIGHT
	if needs_platform:
		buy_button.text = "Buy platform"
		buy_button.icon = preload("res://assets/barrel_platform.png")
		buy_button.tooltip_text = "Add space for three barrels"
	else:
		buy_button.text = "Buy barrel"
		buy_button.icon = preload("res://assets/barrel.png")
		buy_button.tooltip_text = "Place a barrel in the next open spot"
	buy_price.text = str(cost)
	buy_button.disabled = gold < cost
	buy_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if buy_button.disabled else Control.CURSOR_POINTING_HAND
	if buy_button.disabled:
		buy_button.tooltip_text += "\nNeed %d more gold" % (cost - gold)

func _buy_barrel_upgrade() -> void:
	if _needs_platform():
		if platforms.get_child_count() >= MAX_PLATFORMS or not _purchase_upgrade(platform_cost):
			return
		var platform := PLATFORM_SCENE.instantiate()
		platform.position.y = -(platforms.get_child_count() + 1) * ROW_HEIGHT
		platforms.add_child(platform)
	else:
		if not _purchase_upgrade(barrel_cost):
			return
		var slots := platforms.get_child(-1).get_node("Slots")
		var slot := slots.get_child(barrels.size() % BARRELS_PER_ROW)
		var barrel = BARREL_SCENE.instantiate()
		# Match the ground row's offset from its standing surface to the barrel origin.
		barrel.position = $Barrel2.position - platforms.position
		barrel.capacity = $Barrel.capacity
		slot.add_child(barrel)
		_connect_barrel(barrel)
		barrels.append(barrel)
	_update_barrel_shop()

func _schedule_pig_visit() -> void:
	pig_visit_timer.start(randf_range(pig_visit_min, pig_visit_max))

func _on_pig_visit_timeout(force_visit := false) -> void:
	if force_visit:
		_camera.pan_to(pigsty.position.x)
	else:
		var fallen := 0
		for tree in trees:
			fallen += tree.get_fallen_fruits().size()
		if fallen < 3:
			pig_visit_timer.start(1.0)
			return
	pig.wake(trees)

func _schedule_squirrel_peek() -> void:
	squirrel_peek_timer.start(randf_range(9.0, 20.0))

func _on_squirrel_peek_timeout(use_starting_tree := false) -> void:
	var mature := trees.filter(func(tree): return tree.sapling_kind == &"")
	var tree: Node2D = $Tree if use_starting_tree else mature.pick_random()
	_peek_from_tree(tree)

func chase_squirrel(tree: Node2D) -> void:
	squirrel_peek_timer.stop()
	var original := squirrel.texture
	var original_scale := squirrel.scale
	squirrel.texture = preload("res://assets/squirrel_run.png")
	squirrel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	squirrel.scale = Vector2.ONE * 0.058
	squirrel.flip_h = true
	squirrel.rotation = 0
	squirrel.z_index = 5
	squirrel.show()
	var roots := Vector2(tree.global_position.x, 966)
	var chase := create_tween()
	chase.tween_method(func(t: float):
		squirrel.global_position = roots + Vector2(222 * (1.0 - t), -14 * absf(sin(t * PI * 4)))
		squirrel.rotation = sin(t * TAU * 4) * 0.1
	, 0.0, 1.0, 0.74)
	chase.tween_property(squirrel, "rotation", PI / 2.0, 0.12)
	chase.tween_property(squirrel, "global_position", tree.global_position, 0.39)
	await chase.finished
	squirrel.texture = original
	squirrel.scale = original_scale
	squirrel.flip_h = false
	squirrel.z_index = 0
	_peek_from_tree(tree)

func _peek_from_tree(tree: Node2D) -> void:
	var perch: Marker2D = tree.get_node("SquirrelPerch")
	var hidden_position := perch.global_position + Vector2(0, 58)
	var peek_position := perch.global_position + Vector2(0, -14)
	squirrel.global_position = hidden_position
	squirrel.rotation_degrees = 0.0
	squirrel.show()

	var peek := create_tween().set_trans(Tween.TRANS_QUAD)
	peek.tween_property(squirrel, "global_position", peek_position, 0.28).set_ease(Tween.EASE_OUT)
	peek.tween_interval(0.3)
	peek.tween_property(squirrel, "rotation_degrees", randf_range(-7.0, 7.0), 0.24)
	peek.tween_interval(randf_range(0.45, 1.15))
	peek.tween_property(squirrel, "global_position", hidden_position, 0.24).set_ease(Tween.EASE_IN)
	await peek.finished
	squirrel.hide()
	_schedule_squirrel_peek()

func _schedule_fox_visit() -> void:
	fox_visit_timer.start(randf_range(22.0, 40.0))

func _on_fox_visit_timeout(debug_visit := false) -> void:
	if fox_den.away:
		return
	if _fox_trips.is_empty():
		_fox_trips.assign(["hunt", "squirrel", "raid"])
		_fox_trips.shuffle()
		if debug_visit:
			_fox_trips.erase("hunt")
			_fox_trips.append("hunt")
	var trip: String = _fox_trips.pop_back()
	# Cross the top row from left to right, landing on the deck in empty slots.
	var perches: Array[Marker2D] = []
	for column in BARRELS_PER_ROW:
		var index := platforms.get_child_count() * BARRELS_PER_ROW + column
		if index < barrels.size():
			perches.append(barrels[index].get_node("FoxPerch"))
		else:
			perches.append(platforms.get_child(-1).get_node("Slots").get_child(column))

	var fox = fox_scene.instantiate()
	fox.position = fox_den.position
	fox_den.away = true
	add_child(fox)
	if debug_visit:
		_camera.preview(fox)
	await fox.visit(self, trip, perches)
	fox_den.away = false
	if debug_visit:
		_camera.end_preview()
	fox.queue_free()
	_schedule_fox_visit()

func _schedule_hedgehog_visit() -> void:
	hedgehog_visit_timer.start(randf_range(14.0, 28.0))

func _on_hedgehog_visit_timeout(debug_visit := false) -> void:
	if debug_visit:
		_camera.pan_to((hedgehog_home.position.x + $PearTree.position.x) * 0.5)
	var hedgehog = hedgehog_scene.instantiate()
	hedgehog.position = hedgehog_home.position
	add_child(hedgehog)
	await hedgehog.forage(trees)
	hedgehog.queue_free()
	_schedule_hedgehog_visit()

func _route_fruit(fruit_kind: StringName, fruit_texture: Texture2D) -> bool:
	if workshop.special.collect(fruit_kind):
		workshop.save()
		_update_special()
		return true
	for barrel in barrels:
		if barrel.add_fruit(fruit_kind, fruit_texture):
			return true
	return false

func _can_robot_collect(fruit: Node2D, helper: Node2D) -> bool:
	if not is_instance_valid(fruit) or not fruit.is_on_ground():
		return false
	if helper.selected_fruit != &"" and fruit.fruit_kind != helper.selected_fruit:
		return false
	return _has_room_for(fruit.fruit_kind)

func _has_room_for(kind: StringName) -> bool:
	if workshop.special.wants(kind):
		return true
	for barrel in barrels:
		if barrel.can_accept_fruit(kind):
			return true
	return false

func _find_robot_fruit(from_position: Vector2, helper: Node2D) -> Node2D:
	var nearest: Node2D
	var nearest_distance := INF
	for tree in trees:
		for fruit in tree.get_fallen_fruits():
			if not _can_robot_collect(fruit, helper) or _claimed_by_other(fruit, helper):
				continue
			var distance: float = from_position.distance_squared_to(fruit.global_position)
			if distance < nearest_distance:
				nearest = fruit
				nearest_distance = distance
	return nearest

func _on_bottle_collected(fruit_kind: StringName) -> void:
	bottle_counts[fruit_kind] += 1
	if current_order and not current_order.special:
		order_scroll.update_stock(bottle_counts)

func _present_orders(earned := 0) -> void:
	if workshop.special.pending:
		order_picker.present_special(workshop.special.pending, workshop.special.collected, earned)
	else:
		order_picker.present(bottle_counts, earned)

func _accept_order(order: Order) -> void:
	if current_order != null:
		return
	current_order = order
	if order.special:
		workshop.special.accepted = true
		workshop.save()
		order_scroll.display(order, workshop.special.collected)
		_update_special()
	else:
		order_scroll.display(order, bottle_counts)

func _update_special() -> void:
	order_scroll.update_stock(workshop.special.collected)
	if workshop.special.finished() and Progress.Rewards.eligible(workshop.inventory).is_empty():
		order_scroll.action.text = "Open bench"
		order_scroll.action.tooltip_text = "Assemble a robot to make room for a new part"
	else:
		order_scroll.action.tooltip_text = ""

func _after_bench() -> void:
	if not current_order:
		_present_orders()
	elif current_order.special:
		_update_special()

func _can_ship_order() -> bool:
	if current_order and current_order.special:
		return workshop.special.finished()
	return current_order != null and current_order.packed(bottle_counts) == current_order.quantity

func _ship_order() -> void:
	if not _can_ship_order():
		return
	if current_order.special:
		var part := workshop.claim_part()
		if part.is_empty():
			bench.open()
			return
		current_order = null
		order_scroll.hide()
		order_scroll.action.tooltip_text = ""
		bench.announce(part)
		return
	var shipped := current_order
	current_order = null
	order_scroll.hide()
	for kind in shipped.needs:
		bottle_counts[kind] -= shipped.needs[kind]
	gold += shipped.reward
	bottle_crate.show_stock(bottle_counts, {
		&"apple": still.bottle_scene, &"plum": still.plum_bottle_scene, &"pear": still.pear_bottle_scene
	})
	workshop.special.regular_shipped()
	workshop.save()
	_present_orders(shipped.reward)

func _purchase_upgrade(cost: int) -> bool:
	if gold < cost:
		return false
	gold -= cost
	return true
