extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/OrchardTest.gd
## Always isolate these tests from the player's workshop.
const GAME = preload("res://scenes/Game.tscn")
const Crew = preload("res://scripts/OrchardCrew.gd")
const Order = preload("res://scripts/OrchardOrder.gd")
var game
var save_path: String

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var temp := FileAccess.create_temp(FileAccess.WRITE, "orchard-test", "cfg", true)
	assert(temp)
	save_path = temp.get_path_absolute()
	temp.close()
	var clean := ConfigFile.new()
	clean.set_value("workshop", "version", 2)
	assert(clean.save(save_path) == OK)
	var restored: bool = await _test_restoration()
	if not restored:
		quit(1)
		return
	game.queue_free()
	await process_frame
	var old := ConfigFile.new()
	old.set_value("workshop", "version", 1)
	old.set_value("workshop", "parts", {"cells": ["kettle/head"]})
	old.set_value("workshop", "built", {"rivet": 1})
	assert(old.save(save_path) == OK)
	var ok: bool = await _test()
	if is_instance_valid(game):
		game.queue_free()
	# Drain the audio mixer after the final delivery before shutting down.
	await process_frame
	OS.delay_msec(80)
	await process_frame
	DirAccess.remove_absolute(save_path)
	if ok:
		print("Orchard save, pause, crew and order tests passed")
	quit(0 if ok else 1)

func _load_game() -> void:
	if is_instance_valid(game):
		assert(game.workshop.save())
		game.queue_free()
		await process_frame
	paused = false
	game = GAME.instantiate()
	game.workshop.path = save_path
	root.add_child(game)
	for timer in [game.squirrel_peek_timer, game.fox_visit_timer, game.hedgehog_visit_timer, game.pig_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0
	for robot in game._helpers:
		robot.set_physics_process(false)
	await process_frame

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _ship() -> void:
	for kind in game.current_order.needs:
		game.bottle_counts[kind] = game.current_order.needs[kind]
	game._ship_order()

func _finish_special() -> void:
	var special = game.workshop.special
	if not special.pending:
		for i in special.threshold - special.regular_count:
			special.regular_shipped()
		game._show_special()
	for kind in special.pending.needs:
		for i in special.pending.needs[kind] - game.bottle_counts[kind]:
			game.still.bottle_collected.emit(kind)
	assert(not game.special_scroll.action.disabled)

func _test_restoration() -> bool:
	await _load_game()
	game.order_picker.cards[0].action.pressed.emit()
	# Stock already on the shelf counts for either order. Shipping the
	# regular one must immediately invalidate the other claim.
	var kind = game.current_order.needs.keys()[0]
	for i in game.current_order.quantity:
		game.still.bottle_collected.emit(kind)
	_finish_special()
	assert(not game.order_scroll.action.disabled)
	game.order_scroll.action.pressed.emit()
	assert(game.special_scroll.action.disabled)
	game._ship_special()
	assert(not game.bench.visible and game.workshop.special.pending)
	game.order_picker.cards[2].action.pressed.emit()
	_finish_special()
	for fruit in game.current_order.needs:
		for i in game.current_order.needs[fruit] - game.bottle_counts[fruit]:
			game.still.bottle_collected.emit(fruit)
	assert(not game.order_scroll.action.disabled)
	var before: Dictionary = game.bottle_counts.duplicate()
	var request = game.workshop.special.pending
	game.special_scroll.action.pressed.emit()
	assert(game.bench._restoration.visible)
	game.bench._restoration.get_node("Close").pressed.emit()
	assert(not paused and not game.bench.visible)
	assert(game.bottle_counts == before and game.workshop.can_restore_frame())
	game._ship_special()
	game.bench._choose_buttons.rivet.pressed.emit()
	assert(game.bench._reward.visible and game.workshop.Rewards.pool_for(game.workshop.inventory).size() == 4)
	assert(not game.workshop.special.pending and game.order_scroll.action.disabled)
	for fruit in request.needs:
		assert(game.bottle_counts[fruit] == before[fruit] - request.needs[fruit])
	assert(game.workshop.orchard.stock == game.bottle_counts)
	var surplus: Dictionary = game.bottle_counts.duplicate()
	game._ship_order()
	assert(game.bottle_counts == surplus and game.current_order)
	game.bench._reward.get_node("Close").pressed.emit()
	assert(not paused and not game.bench.visible)
	await _load_game()
	assert(game.bottle_counts == surplus and not game.workshop.special.pending)
	assert(game.workshop.blueprint == "rivet" and game.workshop.restored_frame == "rivet")
	assert(game.workshop.assembly.installed("rivet") == 4)
	game.bench.open()
	assert(game.bench._workshop.visible)
	game.bench._drawer.pressed.emit()
	assert(game.bench.customizer.is_visible_in_tree())
	game.bench._custom_panel.get_node("Close").pressed.emit()
	assert(not paused and not game.bench.visible)
	await _load_game()
	assert(game.workshop.blueprint == "rivet")
	for i in 4:
		_finish_special()
		game._ship_special()
		game.bench.dismiss()
	assert(game.workshop.inventory.spares.claw == 1 and game.workshop.inventory.spares.bucket == 1)
	_finish_special()
	game._ship_special()
	assert(game.bench._workshop.visible and game.bottle_counts == game.workshop.special.pending.needs)
	for id in game.workshop.inventory.cells.duplicate():
		if not id.is_empty():
			assert(game.workshop.inventory.install(id, id))
	assert(not game.bench.assemble_button.disabled)
	game.bench.assemble_button.pressed.emit()
	assert(game.bench._close.disabled)
	await _frames(200)
	assert(not game.bench._close.disabled)
	assert(game._helpers.size() == 3 and game.workshop.assembly.built.rivet == 1)
	game.bench._close.pressed.emit()
	assert(not paused and not game.bench.visible)
	game._ship_special()
	assert(game.workshop.Rewards.pool_for(game.workshop.inventory).size() == 8)
	game.bench.dismiss()
	await _load_game()
	assert(game._helpers.size() == 3 and game.workshop.Rewards.pool_for(game.workshop.inventory).size() == 8)
	assert(not game.workshop.can_restore_frame())
	return await _test_checkpoints()

func _test_checkpoints() -> bool:
	paused = true
	game.gold = 100
	await _frames(2)
	var writes := [0]
	game.workshop.saved.connect(func(): writes[0] += 1)
	assert(game.crew.gear.toggle(game, game.robot_helper, "tracks"))
	assert(writes[0] == 1 and game.gold == 90)
	await _frames(2)
	assert(writes[0] == 1)
	# An edit following an immediate save in the same frame still needs a write.
	game.gold = 81
	assert(game.workshop.save())
	game.gold = 82
	await _frames(2)
	assert(writes[0] == 3 and game.workshop.orchard.gold == 82)
	game.gold = 83
	game.workshop.writable = false
	assert(not game.workshop.save() and game._save_pending)
	game.workshop.writable = true
	await _frames(2)
	assert(writes[0] == 4 and game.workshop.orchard.gold == 83)
	paused = false
	_finish_special()
	await _frames(2)
	var before: int = writes[0]
	game._ship_special()
	await _frames(2)
	assert(writes[0] == before + 1 and not game.workshop.special.pending)
	game.bench.dismiss()
	return true

func _test() -> bool:
	await _load_game()
	assert(game.workshop.inventory.owns("rivet/head"))
	assert(game._helpers.size() == 3)
	assert(not game.workshop.can_restore_frame())
	var quick = game.offers[0]
	assert(quick.reward == 5 and quick.welcome == 5 - quick.quantity)
	assert(not game.offers[1].needs.has(quick.needs.keys()[0]))
	await _load_game()
	assert(game.offers[0].snapshot() == quick.snapshot() and paused)
	game.order_picker.cards[0].action.pressed.emit()
	assert(not paused and game.current_order)
	var kind = quick.needs.keys()[0]
	assert(game.hopper.following and game.robot_helper.selected_fruit == &"")
	var rivet = game.get_node("Rivet")
	game.crew.assign(rivet, Crew.PLUM, 1)
	game.order_scroll.option.pressed.emit()
	assert(paused and game.hopper_panel.visible and game.hopper_panel._follow.button_pressed)
	game.hopper_panel._follow.button_pressed = false
	game.hopper_panel.dismiss()
	assert(not game.hopper.following and not paused)
	assert(rivet.selected_fruit == &"plum" and game.robot_helper.selected_fruit == &"")
	assert(not game.crew.covers(game.get_node("Tree"), rivet))
	for barrel in game.barrels:
		barrel.add_fruit(&"plum" if kind != &"plum" else &"apple", null)
	game.crew.refresh()
	assert(game.robot_helper.selected_fruit == &"")
	game.workshop.special.regular_count = game.workshop.special.threshold - 1
	_ship()
	assert(game.gold == 5 and game.deliveries == 1)
	assert(game.workshop.special.pending and game.special_scroll.visible)
	assert(game.offers[0].welcome == 0 and game.offers[1].customer == Order.Customer.BOTANIST)
	game.order_picker.cards[1].action.pressed.emit()
	var botanist = game.current_order
	game._route_fruit(&"plum", null)
	game._route_fruit(&"plum", null)
	game._route_fruit(&"apple", null)
	var request = game.workshop.special.pending
	assert(request.packed(game.bottle_counts) == 0 and game.special_scroll.action.disabled)
	game.still.bottle_collected.emit(&"plum")
	assert(game.special_scroll._counts.plum.text == "1 / %d" % request.needs.plum)
	game.special_scroll.option.pressed.emit()
	assert(paused and game.inventory_panel.visible)
	var requested = botanist.needs.keys()[0]
	var missing: int = botanist.quantity + request.needs[requested] - game.bottle_counts[requested]
	assert(game.inventory_panel._details[requested].text == "Need %d more" % missing)
	game.inventory_panel.dismiss()
	game.gold = 90
	game._buy_barrel_upgrade()
	game._buy_barrel_upgrade()
	assert(game.still.add_boiler() and game.still.install_conveyor())
	assert(game.plant_tree(&"pear", -760))
	assert(game.trees[0].sapling_kind == &"pear")
	assert(game.varieties.apple.fertilize())
	game.fox_den.deposit("gold")
	game.fox_den.lanterns = 2
	game.pigsty._landed(true)
	game.get_node("UI/Fertilizer").add_bags(2)
	game.varieties.apple.drop_fruit(Vector2(175, 870))
	var fruit = game.varieties.apple.active_fruits[0]
	for i in 5:
		game.barrels[3].add_fruit(&"pear", null)
	assert(game.still.start_distilling(5, &"apple"))
	await _frames(48)
	game.bench.open()
	var left = game.barrels[3]._timer.time_left
	var fresh = fruit._stage_timer.time_left
	await _frames(1050)
	assert(is_instance_valid(fruit) and fruit._stage_timer.time_left == fresh)
	assert(game.barrels[3]._timer.time_left == left and game.still.pending_units(&"apple") == 1)
	game.bench.dismiss()
	var shop = game.get_node("UI/SaplingShop")
	shop.open()
	shop._choose(&"pear")
	await _frames(12)
	assert(paused and fruit._stage_timer.time_left == fresh)
	shop.cancel()
	assert(not paused)
	var before = game.gold
	var progress = game.workshop.special.snapshot()
	await _load_game()
	assert(not paused and game.gold == before)
	assert(not game.hopper.following and game.robot_helper.selected_fruit == &"")
	assert(game.gold_count.text == str(game.gold))
	assert(game.current_order.snapshot() == botanist.snapshot() and game.workshop.special.snapshot() == progress)
	assert(game.crew.job(game.get_node("Rivet")).area == 1 and game.get_node("Rivet").selected_fruit == &"plum")
	assert(game.trees.size() == 4 and game.trees[0].sapling_kind == &"pear")
	assert(game.varieties.apple.fertilizer_left > 28 and game.varieties.apple.active_fruits.size() == 1)
	assert(game.pigsty.waiting == 1 and game.get_node("UI/Fertilizer").inventory == 2)
	game.pigsty.bag.pressed.emit()
	assert(game.pigsty.waiting == 0 and game.get_node("UI/Fertilizer").inventory == 3)
	game.get_node("UI/Fertilizer")._finish()
	assert(game.fox_den.lanterns == 2 and game.fox_den.stash == ["gold"])
	assert(game.barrels.size() == 4 and game.barrels[3]._timer.time_left > 6.0)
	assert(game.still.conveyor_installed and game.still.boiler_count == 2)
	assert(game.bottle_counts.plum == 1 and game.special_scroll._counts.plum.text.begins_with("1 /"))
	var special = game.workshop.special
	for i in special.threshold:
		special.regular_shipped()
	assert(special.queued == 1)
	special.restore(special.snapshot())
	assert(special.queued == 1)
	_finish_special()
	game._ship_special()
	assert(game.bench.visible and game.current_order.customer == Order.Customer.BOTANIST)
	assert(special.pending and special.queued == 0 and game.special_scroll.action.disabled)
	assert(game.get_node("UI/InventoryButton/Total/Count").text == "0")
	assert(game.workshop.orchard.stock == game.bottle_counts)
	game.bench.dismiss()
	_ship()
	assert(game.rare_saplings == 1)
	for i in 3:
		game.order_picker.cards[2].action.pressed.emit()
		_ship()
	assert(game.festival_stars == 3 and game.rare_saplings == 2)
	game.order_picker.cards[0].action.pressed.emit()
	assert(game.plant_tree(&"apple", 2700, true))
	var units = game.bottle_counts.apple
	for i in 600:
		await process_frame
		if game.still.state == game.still.State.CONVEYING:
			break
	assert(game.still.state == game.still.State.CONVEYING)
	await _load_game()
	await _frames(210)
	assert(game.bottle_counts.apple == units + 1)
	assert(game.rare_saplings == 1 and game.trees.back().sunburst)
	assert(game.workshop.inventory.owns("rivet/head"))
	var sale_shop = game.get_node("UI/SaplingShop")
	var pear = game.trees.front()
	var balance = game.gold
	assert(not game.sell_tree(game.varieties.pear))
	sale_shop.open()
	sale_shop.sell_button.pressed.emit()
	await process_frame
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = pear.get_global_transform_with_canvas().origin + Vector2(0, 120)
	sale_shop._gui_input(click)
	assert(sale_shop.sale_target == pear and sale_shop.confirmation.is_visible_in_tree())
	sale_shop._back_to_selection()
	assert(game.gold == balance and game.trees.has(pear))
	sale_shop._gui_input(click)
	sale_shop.confirm_button.pressed.emit()
	assert(not paused and game.gold == balance + game.tree_sale_price)
	assert(not game.sell_tree(pear) and game.planting_error(-760).is_empty())
	await _load_game()
	assert(game.trees.size() == 4 and game.trees.back().sunburst)
	assert(game.gold == balance + game.tree_sale_price and game.plant_tree(&"apple", -760))
	return true
