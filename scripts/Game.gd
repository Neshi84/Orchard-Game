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
@export_range(1, 99) var tree_sale_price := 3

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
@onready var hopper = $FruitHopper
@onready var platforms: Node2D = $BarrelPlatforms
@onready var buy_button: Button = $BuyBarrel
@onready var buy_price: Label = $BuyBarrel/Price/Amount
@onready var _shop_start_y := buy_button.position.y
@onready var still = $Still
@onready var robot_helper = $RobotHelper
@onready var pip = $Pip
@onready var bottle_crate = $BottleCrate
@onready var bottle_scenes := {
	&"apple": still.bottle_scene, &"plum": still.plum_bottle_scene, &"pear": still.pear_bottle_scene
}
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
var fresh_start := false
var audio := preload("res://scripts/audio/WorkshopMix.gd").new()
var feedback := preload("res://scripts/audio/InterfaceAudio.gd").new()
var preview_robot_v2 := OS.is_debug_build() and "--robot-v2" in OS.get_cmdline_user_args()
var bench := Bench.new()
var _helpers: Array[Node2D] = []
var crew := preload("res://scripts/OrchardCrew.gd").new()
var crew_panel := preload("res://scripts/CrewPanel.gd").new()
var hopper_panel := preload("res://scripts/FruitHopperPanel.gd").new()
var inventory_panel := preload("res://scripts/BottleInventory.gd").new()
var special_scroll := preload("res://scripts/OrderScroll.gd").new()
var offers: Array[Order] = []
var deliveries := 0
var festival_stars := 0
var _save_pending := false
var _autosave := 0.0
const OrchardSave = preload("res://scripts/OrchardSave.gd")
var _fox_trips: Array[String] = []
var rare_saplings := 0
var gold := 0:
	set(value):
		gold = value
		if is_node_ready():
			gold_count.text = str(gold)
			request_save()
			_update_barrel_shop()
			for station in _stills:
				station.set_available_coins(gold)

func _ready() -> void:
	if workshop.path != Progress.SAVE_PATH:
		feedback.path = ""
	add_child(feedback)
	add_child(audio)
	if not fresh_start:
		workshop.restore()
	crew.game = self
	_setup_world_navigation()
	for kind in varieties:
		var tree = varieties[kind]
		tree.set_meta("variety", kind)
		tree.accept_fruit = _route_fruit
	pip.station = still
	hopper.can_route = _has_room_for
	hopper.route = _route_fruit.bind(true)
	hopper.order_priorities = _order_priorities
	hopper.purchase = _purchase_upgrade
	hopper.received.connect(request_save)
	hopper.follow_changed.connect(request_save)
	for barrel in barrels:
		_connect_barrel(barrel)
	buy_button.pressed.connect(_buy_barrel_upgrade)
	_update_barrel_shop()
	crew.gear.inventory = workshop.inventory
	_register_helper(robot_helper, "rivet")
	_register_helper($Rivet, "rivet")
	workshop.assembly.completed.connect(_spawn_helper)
	for model in workshop.assembly.built:
		for i in workshop.assembly.built[model]:
			_spawn_helper(model)
	if not workshop.legacy_gear.is_empty():
		crew.gear.restore(_helpers, workshop.legacy_gear)
	still.bottle_crate = bottle_crate
	_stills.append(still)
	still.purchase_upgrade = _purchase_upgrade
	still.set_available_coins(gold)
	still.bottle_collected.connect(_on_bottle_collected)
	audio.bind_world(self)
	feedback.watch(inventory_panel, &"inventory")
	for panel in [hopper_panel, crew_panel, bench, $UI/PauseMenu]:
		feedback.watch(panel)
	$UI/PauseMenu.feedback = feedback
	workshop.assembly.completed.connect(feedback.play.bind(&"unlock").unbind(1))
	workshop.inventory.part_moved.connect(feedback.play.bind(&"fit"))
	hopper.follow_changed.connect(feedback.play.bind(&"press"))
	order_scroll.action.pressed.connect(_ship_order)
	order_scroll.option.pressed.connect(hopper_panel.open)
	special_scroll.name = "WorkshopRequest"
	special_scroll.size = Vector2(300, 411)
	special_scroll.position = Vector2(1201, 132)
	special_scroll.hide()
	$UI.add_child(special_scroll)
	$UI.move_child(special_scroll, order_scroll.get_index())
	special_scroll.action.pressed.connect(_ship_special)
	special_scroll.option.pressed.connect(inventory_panel.open)
	$UI/PauseMenu.save_game = workshop.save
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
	if not workshop.orchard.is_empty():
		OrchardSave.restore(self, workshop.orchard)
	if preview_robot_v2:
		robot_helper.add_child(load("res://scripts/robots/v2/RobotV2Adapter.gd").new())
	_show_special()
	if current_order:
		order_scroll.display(current_order, bottle_counts, inventory_panel.bottle_textures)
		if workshop.orchard.get("rolled", false):
			order_scroll._animate_roll(true)
	else:
		_present_orders()
	if special_scroll.visible and workshop.orchard.get("special_rolled", false):
		special_scroll._animate_roll(true)
	crew.refresh()
	workshop.capture = OrchardSave.snapshot.bind(self)
	# A successful inventory or pause save includes all earlier requests.
	workshop.saved.connect(func(): _save_pending = false)
	request_save()

func request_save() -> void:
	if _save_pending or not workshop.capture.is_valid() or workshop.path.is_empty():
		return
	_save_pending = true
	_checkpoint.call_deferred()

func _checkpoint() -> void:
	if not _save_pending:
		return
	_save_pending = false
	if is_inside_tree() and not is_queued_for_deletion():
		workshop.save()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and workshop.capture.is_valid():
		workshop.save()

func _process(delta: float) -> void:
	crew.tick(delta)
	_autosave += delta
	if _autosave >= 8.0:
		_autosave = 0.0
		request_save()

func _draw() -> void:
	_shadow(hopper.position, 53)
	# Contact shadows beneath the fixed equipment and the three ground slots.
	for column in BARRELS_PER_ROW:
		var foot: Vector2 = barrels[column].position + Vector2(-66, 159)
		_shadow(foot, 61)
	_shadow(hedgehog_home.position - Vector2(0, 15), 138)
	_shadow(fox_den.position - Vector2(0, 16), 191)
	_shadow(pip.position + Vector2(0, 198), 31)
	_shadow(still.position + Vector2(-116, 132), 117)
	_shadow(still.position + Vector2(145, 132), 166)
	_shadow(bottle_crate.position + Vector2(0, 32), 73)

func _shadow(foot: Vector2, radius: float) -> void:
	var half := Vector2(radius, clampf(radius * 0.16, 6.0, 13.0))
	draw_texture_rect(SHADE, Rect2(foot - half, half * 2.0), false)

func _register_helper(robot: Node2D, model: String) -> void:
	_helpers.append(robot)
	audio.watch_robot(robot)
	crew.register(robot, model)
	robot.get_node("FruitPicker").manage = crew_panel.open.bind(robot)
	robot.find_fruit = _find_robot_fruit.bind(robot)
	robot.can_collect = _can_robot_collect.bind(robot)
	robot.trees = trees
	robot.covers_tree = crew.covers.bind(robot)
	robot.crew_id = robot.get_meta("crew_id")
	robot.hopper = hopper
	hopper.space_opened.connect(robot.wake_for_space)
	robot.has_room = hopper.has_space.bind(robot.crew_id)
	robot.accept_pickup = hopper.accept_pickup.bind(robot.crew_id)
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
		if other == robot or not is_instance_valid(other._target):
			continue
		if other.reserves(fruit):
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
	var views := HBoxContainer.new()
	controls.add_child(views)
	var follow_button := Button.new()
	follow_button.text = "Follow robot (F)"
	follow_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	follow_button.focus_mode = Control.FOCUS_NONE
	follow_button.pressed.connect(func():
		_camera.follow_target()
	)
	views.add_child(follow_button)
	var warehouse_button := Button.new()
	warehouse_button.name = "WarehouseView"
	warehouse_button.text = "View warehouse"
	warehouse_button.focus_mode = Control.FOCUS_NONE
	warehouse_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warehouse_button.pressed.connect(func(): _camera.pan_to(bottle_crate.warehouse.global_position.x))
	views.add_child(warehouse_button)
	var shop := SaplingShop.new()
	$UI.add_child(shop)
	shop.setup(self, controls, _camera)
	feedback.watch(shop)
	if OS.is_debug_build():
		var debug := preload("res://scripts/DebugDialog.gd").new()
		$UI.add_child(debug)
		debug.setup(self, controls, shop)
		debug.add_animal("Pig", preload("res://assets/pig.png"), pig_visit_timer, _on_pig_visit_timeout.bind(true))
		debug.add_animal("Squirrel", squirrel.texture, squirrel_peek_timer, _on_squirrel_peek_timeout.bind(true))
		debug.add_animal("Fox", preload("res://assets/fox.png"), fox_visit_timer, _on_fox_visit_timeout.bind(true))
		debug.add_animal("Hedgehog", preload("res://assets/hedgehog.png"), hedgehog_visit_timer, _on_hedgehog_visit_timeout.bind(true))
	$UI.add_child(crew_panel)
	crew_panel.setup(crew, controls)
	$UI.add_child(hopper_panel)
	hopper_panel.setup(hopper)
	$UI.add_child(inventory_panel)
	inventory_panel.setup(self)
	$UI.add_child(bench)
	bench.setup(workshop, controls, crew)
	bench.closed.connect(_after_bench)
	bench.claim_requested.connect(_ship_special)
	var fertilizer := preload("res://scripts/Fertilizer.gd").new()
	$UI.add_child(fertilizer)
	fertilizer.setup(controls, pigsty, trees, _camera)
	fox_den.setup(controls, _camera)
	fox_den.reward.connect(_receive_find)
	fox_den.changed.connect(request_save)
	pigsty.bag_ready.connect(request_save)
	pigsty.collected.connect(request_save.unbind(1))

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
	if absf(x - fox_den.position.x) < 200.0 + TREE_CLEARANCE:
		return "Too close to the fox den"
	if absf(x - hedgehog_home.position.x) < TREE_SPACING:
		return "Too close to the hedgehog's stump"
	# Keep the workshop and loading bay clear. The road runs in front of the trees.
	if x > platforms.position.x - 218.0 - TREE_CLEARANCE and x < bottle_crate.position.x + 67.0 + TREE_CLEARANCE:
		return "Too close to the workshop"
	if bottle_crate.warehouse.blocks_tree(x, TREE_CLEARANCE):
		return "Too close to the warehouse"
	for tree in trees:
		if absf(tree.position.x - x) < TREE_SPACING:
			return "Too close to another tree"
	return ""

func plant_tree(kind: StringName, x: float, sunburst := false) -> bool:
	if not varieties.has(kind) or (sunburst and kind != &"apple") or not planting_error(x, sunburst).is_empty():
		feedback.play(&"blocked")
		return false
	if sunburst:
		rare_saplings -= 1
	else:
		gold -= sapling_cost
	_add_tree(kind, x, sunburst, kind)
	feedback.play(&"buy")
	request_save()
	return true

func tree_sale_error(tree: Node2D) -> String:
	if not is_instance_valid(tree) or not trees.has(tree):
		return "Choose a planted tree"
	if tree in varieties.values():
		return "Starter trees stay in the orchard"
	for robot in _helpers:
		if robot._busy and robot._last_tree == tree:
			return "Rivet is harvesting here. Resume play and try again."
	return ""

func sell_tree(tree: Node2D) -> bool:
	if not tree_sale_error(tree).is_empty():
		return false
	# The crew and visiting animals hold references to this sorted array.
	trees.erase(tree)
	for robot in _helpers:
		if is_instance_valid(robot._target) and robot._target.get_parent() == tree:
			robot.cancel_target()
		if robot._last_tree == tree:
			robot._last_tree = null
	tree.queue_free()
	gold += tree_sale_price
	feedback.play(&"buy")
	crew.refresh()
	return true

func _add_tree(kind: StringName, x: float, sunburst: bool, young: StringName) -> Node2D:
	var template = varieties[kind]
	var tree = load(template.scene_file_path).instantiate()
	tree.position = Vector2(x, template.position.y)
	tree.scale = template.scale
	tree.z_index = template.z_index
	tree.fruit_scene = template.fruit_scene
	tree.max_fruits = template.max_fruits
	tree.accept_fruit = _route_fruit
	tree.set_meta("variety", kind)
	tree.sapling_kind = young
	tree.sunburst = sunburst
	add_child(tree)
	trees.append(tree)
	trees.sort_custom(func(a, b): return a.position.x < b.position.x)
	return tree

func _needs_platform() -> bool:
	return barrels.size() == (platforms.get_child_count() + 1) * BARRELS_PER_ROW

func _connect_barrel(barrel: Area2D) -> void:
	barrel.accept_batch = still.start_distilling
	pip.watch(barrel)
	barrel.emptied.connect(hopper.refresh.unbind(1))
	barrel.emptied.connect(func(_amount): audio.play(&"lid", barrel.rim_point.global_position))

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
		buy_button.tooltip_text = "Three slots. First barrel costs %d more gold (%d total)." % [barrel_cost, platform_cost + barrel_cost]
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
	if _needs_platform() and platforms.get_child_count() >= MAX_PLATFORMS:
		return
	if _purchase_upgrade(platform_cost if _needs_platform() else barrel_cost):
		_add_barrel_upgrade()

func _add_barrel_upgrade() -> void:
	if _needs_platform():
		var platform := PLATFORM_SCENE.instantiate()
		platform.position.y = -(platforms.get_child_count() + 1) * ROW_HEIGHT
		platforms.add_child(platform)
	else:
		var slots := platforms.get_child(-1).get_node("Slots")
		var slot := slots.get_child(barrels.size() % BARRELS_PER_ROW)
		var barrel = BARREL_SCENE.instantiate()
		# Match the ground row's offset from its standing surface to the barrel origin.
		barrel.position = $Barrel2.position - platforms.position
		barrel.capacity = $Barrel.capacity
		slot.add_child(barrel)
		_connect_barrel(barrel)
		barrels.append(barrel)
		hopper.refresh()
	_update_barrel_shop()

func _schedule_pig_visit() -> void:
	pig_visit_timer.start(randf_range(pig_visit_min, pig_visit_max))

func _on_pig_visit_timeout(force_visit := false) -> void:
	if force_visit:
		_camera.pan_to(pigsty.position.x)
		pig.wake(trees)
		return
	var fallen := 0
	for tree in trees:
		for fruit in tree.active_fruits:
			if fruit.is_on_ground():
				fallen += 1
				if fallen == 3:
					pig.wake(trees)
					return
	pig_visit_timer.start(1.0)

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
	squirrel.flip_h = false
	squirrel.rotation = 0
	squirrel.z_index = 5
	squirrel.show()
	var roots := Vector2(tree.global_position.x, 966)
	var chase := create_tween()
	chase.tween_method(func(t: float):
		squirrel.global_position = roots + Vector2(-222 * (1.0 - t), -14 * absf(sin(t * PI * 4)))
		squirrel.rotation = sin(t * TAU * 4) * 0.1
	, 0.0, 1.0, 0.74)
	chase.tween_property(squirrel, "rotation", -PI / 2.0, 0.12)
	chase.tween_property(squirrel, "global_position", tree.global_position, 0.39)
	await chase.finished
	squirrel.texture = original
	squirrel.scale = original_scale
	squirrel.flip_h = false
	squirrel.z_index = 0
	if is_instance_valid(tree):
		_peek_from_tree(tree)
	else:
		squirrel.hide()
		_schedule_squirrel_peek()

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

func _best_barrel(kind: StringName) -> Area2D:
	# The first barrel in the row may have just been emptied. Finish a
	# matching batch elsewhere on the racks before starting a new one.
	var best: Area2D
	for barrel in barrels:
		if not barrel.can_accept_fruit(kind):
			continue
		if not best or barrel.current_amount > best.current_amount:
			best = barrel
	return best

func bottles_requested(kind: StringName) -> int:
	var total: int = current_order.needs.get(kind, 0) if current_order else 0
	if workshop.special.pending:
		total += workshop.special.pending.needs[kind]
	return total

func _order_priorities() -> Array[StringName]:
	var kinds: Array[StringName] = []
	var amounts := {}
	if current_order:
		for kind in current_order.needs:
			if current_order.needs[kind] <= bottle_counts[kind] + crew.underway(kind):
				continue
			# Finish the closest batch first. Keep the order's listing for ties.
			var barrel := _best_barrel(kind)
			var amount: int = barrel.current_amount if barrel else 0
			var index := kinds.size()
			while index > 0 and amounts[kinds[index - 1]] < amount:
				index -= 1
			kinds.insert(index, kind)
			amounts[kind] = amount
	# A bottle can cover either order, but producing enough for both takes
	# the sum of their requirements. Keep regular shortages first.
	if workshop.special.pending:
		for kind in Order.FRUITS:
			if kind not in kinds and bottles_requested(kind) > bottle_counts[kind] + crew.underway(kind):
				kinds.append(kind)
	return kinds

func _route_fruit(fruit_kind: StringName, fruit_texture: Texture2D, from_hopper := false) -> bool:
	var barrel := _best_barrel(fruit_kind)
	if not barrel or not barrel.add_fruit(fruit_kind, fruit_texture):
		return false
	if from_hopper:
		hopper.barrel_delivery.emit(fruit_kind, barrel.rim_point.global_position)
	else:
		audio.play(&"wood", barrel.rim_point.global_position)
		if hopper.stored:
			hopper.refresh()
	return true

func _can_robot_collect(fruit: Node2D, helper: Node2D) -> bool:
	if not is_instance_valid(fruit) or not fruit.is_on_ground():
		return false
	if not crew.covers(fruit.get_parent(), helper):
		return false
	if helper.selected_fruit != &"" and fruit.fruit_kind != helper.selected_fruit:
		return false
	return helper.has_room.call(fruit.fruit_kind)

func _has_room_for(kind: StringName) -> bool:
	for barrel in barrels:
		if barrel.can_accept_fruit(kind):
			return true
	return false

func _find_robot_fruit(from_position: Vector2, helper: Node2D) -> Node2D:
	if not helper.has_room.call(&""):
		return null
	var nearest: Node2D
	var nearest_distance := INF
	# Each synchronous search sees the latest claims and receiving slots.
	var claimed := {}
	for other in _helpers:
		if other == helper or not is_instance_valid(other._target):
			continue
		# Whole-tree shaker reservations only cover ripe fruit on branches.
		if other._target.is_on_ground() and other.reserves(other._target):
			claimed[other._target] = true

	for tree in trees:
		var kind: StringName = tree.get_meta("variety")
		if helper.selected_fruit != &"" and helper.selected_fruit != kind:
			continue
		if not crew.covers(tree, helper):
			continue
		# Preserve tree and fruit order for ties. Dropped cargo can be far
		# from its parent tree, so use the fruit's actual position.
		for fruit in tree.active_fruits:
			if not fruit.is_on_ground() or claimed.has(fruit):
				continue
			var distance: float = from_position.distance_squared_to(fruit.global_position)
			if distance < nearest_distance:
				nearest = fruit
				nearest_distance = distance
	return nearest

func _on_bottle_collected(fruit_kind: StringName) -> void:
	var waiting: bool = current_order != null and order_scroll.action.disabled
	var special_waiting: bool = workshop.special.pending != null and special_scroll.action.disabled
	bottle_counts[fruit_kind] += 1
	inventory_panel.update_total()
	if current_order:
		order_scroll.update_stock(bottle_counts)
	_update_special()
	if (waiting and not order_scroll.action.disabled) or (special_waiting and not special_scroll.action.disabled):
		feedback.play(&"notice")
	request_save()

func _stock_display() -> void:
	inventory_panel.update_total()
	bottle_crate.show_stock(bottle_counts, bottle_scenes)

func _present_orders(shipped: Order = null) -> void:
	if offers.is_empty():
		offers = Order.offers(bottle_counts, deliveries)
	var special := workshop.special
	var remaining := special.threshold - special.regular_count
	var progress := "Workshop request in %d deliveries" % remaining if remaining != 1 else "Workshop request after this delivery"
	if special.pending:
		progress = "Professor Cog’s request runs alongside your order"
	if workshop.blueprint:
		progress += "   •   %s %s" % [Catalog.MODELS[workshop.blueprint].name, workshop.collection_progress(workshop.blueprint)]
	var festival := "Festival stars  %d / 3   •   Every 3 stars earn a Sunburst sapling" % (festival_stars % 3)
	if shipped and shipped.customer == Order.Customer.FESTIVAL and festival_stars % 3 == 0:
		festival = "Festival prize!   +1 Sunburst apple sapling"
	var note := progress + "      |      " + festival
	order_picker.present(bottle_counts, inventory_panel.bottle_textures, offers, shipped, note)

func _accept_order(order: Order) -> void:
	if current_order or order.special or order not in offers:
		return
	current_order = order
	feedback.play(&"press")
	offers.clear()
	order_scroll.display(order, bottle_counts, inventory_panel.bottle_textures)
	crew.refresh()
	request_save()

func _show_special() -> void:
	var special := workshop.special
	if not special.pending:
		special_scroll.hide()
		return
	special_scroll.display(special.pending, bottle_counts, inventory_panel.bottle_textures)
	_update_special()

func _update_special() -> void:
	var special := workshop.special
	if not special.pending:
		return
	special_scroll.update_stock(bottle_counts)
	var status := "Rivet  •  %s owned" % workshop.collection_progress(workshop.blueprint)
	if workshop.can_restore_frame():
		status = "Restore a Rivet frame"
	if special.queued:
		status += "  +%d" % special.queued
	special_scroll.show_progress(status)
	special_scroll.action.tooltip_text = special.pending.perk()
	if not special_scroll.action.disabled:
		if workshop.can_restore_frame():
			special_scroll.action.text = "Restore Rivet"
			special_scroll.action.tooltip_text = "Restore the first frame and collect a workshop reward"
		elif not workshop.has_reward():
			special_scroll.action.text = "Open bench"
			special_scroll.action.tooltip_text = "Assemble Rivet to start another set. Your reward will wait."
		else:
			special_scroll.action.text = "Claim reward"

func _after_bench() -> void:
	crew.refresh()
	_update_special()

func _ship_special() -> void:
	var order := workshop.special.pending
	if not order or order.packed(bottle_counts) != order.quantity:
		feedback.play(&"blocked")
		return
	if workshop.can_restore_frame():
		bench.open(true)
		return
	# Receiving the part saves immediately. Keep the deferred retry on failure.
	if workshop.has_reward():
		request_save()
	var part := workshop.claim_part(bottle_counts)
	if part.is_empty():
		bench.open()
		return
	var was_rolled := special_scroll.rolled
	_show_special()
	_stock_display()
	if current_order:
		order_scroll.update_stock(bottle_counts)
	crew.refresh()
	bench.announce(part)
	feedback.play(&"reward")
	if special_scroll.rolled != was_rolled:
		request_save()

func _ship_order() -> void:
	if not current_order or not current_order.ship(bottle_counts):
		feedback.play(&"blocked")
		return
	var shipped := current_order
	current_order = null
	order_scroll.hide()
	deliveries += 1
	gold += shipped.reward
	if shipped.customer == Order.Customer.BOTANIST:
		rare_saplings += 1
	if shipped.customer == Order.Customer.FESTIVAL:
		festival_stars += 1
		if festival_stars % 3 == 0:
			rare_saplings += 1
	_stock_display()
	var previous := workshop.special.pending
	workshop.special.regular_shipped()
	if not previous and workshop.special.pending:
		_show_special()
	elif previous:
		_update_special()
	_present_orders(shipped)
	feedback.play(&"unlock" if not previous and workshop.special.pending else &"ship")
	request_save()

func _purchase_upgrade(cost: int) -> bool:
	if gold < cost:
		feedback.play(&"blocked")
		return false
	gold -= cost
	feedback.play(&"buy")
	return true
