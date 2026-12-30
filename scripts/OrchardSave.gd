extends RefCounted

## Durable game state only. Animation frames and visitors resume at a safe
## handoff (e.g. a loose pickup on the path instead of in a fox's mouth).
const Order = preload("res://scripts/OrchardOrder.gd")

static func snapshot(game) -> Dictionary:
	var loads = game.pip.deliveries()
	var hopper: Dictionary = game.hopper.snapshot()
	var trees: Array = game.trees.map(func(tree): return tree.snapshot(hopper.stock))
	var orders := []
	for offer in game.offers:
		orders.append(offer.snapshot())
	var helpers := {}
	for robot in game._helpers:
		helpers[robot.get_meta("crew_id")] = robot.position.x
	var den = game.fox_den
	var pickups := []
	for child in game.get_children():
		if child.is_queued_for_deletion():
			continue
		if child.has_meta("find"):
			pickups.append({"find": child.get_meta("find"), "at": child.global_position + child.size / 2})
		elif child.has_meta("stolen_kind") and not child.has_meta("redeemed"):
			pickups.append({"kind": child.get_meta("stolen_kind"), "at": child.global_position})
		elif child.is_in_group("fox") and child.click_area.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			if child.coin.visible:
				pickups.append({"find": child._find, "at": child.coin.global_position})
			if child.bottle_carry.get_child_count():
				var item = child.bottle_carry.get_child(0)
				pickups.append({"kind": item.get_meta("stolen_kind"), "at": child.global_position})
	return {
		"gold": game.gold, "stock": game.bottle_counts.duplicate(),
		"order": game.current_order.snapshot() if game.current_order else {},
		"offers": orders, "deliveries": game.deliveries, "stars": game.festival_stars,
		"rare": game.rare_saplings,
		"trees": trees,
		"platforms": game.platforms.get_child_count(),
		"barrels": game.barrels.map(func(barrel): return barrel.snapshot()),
		"hopper": hopper,
		"station": game.still.snapshot(), "pip": loads[0].duplicate() if loads else {},
		"pip_next": loads[1].duplicate() if loads.size() > 1 else {},
		"helpers": helpers, "jobs": game.crew.jobs.duplicate(true), "follow": game.hopper.following,
		"gear": game.crew.gear.snapshot(),
		"bags": game.get_node("UI/Fertilizer").inventory, "sty": game.pigsty.waiting,
		"guaranteed": game.pigsty._guaranteed, "lanterns": den.lanterns,
		"stash": den.stash.duplicate(), "prizes": den._prizes.duplicate(),
		"trips": game._fox_trips.duplicate(), "pickups": pickups,
		"camera": game._camera.position.x, "tracking": game._camera.follow_robot,
		"rolled": game.order_scroll.rolled, "special_rolled": game.special_scroll.rolled
	}

static func restore(game, saved: Dictionary) -> void:
	game.gold = saved.gold
	game.bottle_counts.assign(saved.stock)
	game.deliveries = saved.deliveries
	game.festival_stars = saved.stars
	game.rare_saplings = saved.rare
	if not saved.order.is_empty():
		game.current_order = Order.restore(saved.order)
	for offer in saved.offers:
		game.offers.append(Order.restore(offer))

	var fertilizer = game.get_node("UI/Fertilizer")
	for data in saved.trees:
		var tree = game.varieties[data.kind]
		# Starter positions belong to the scene. A planted tree must be at
		# least one planting interval away from its variety's starter.
		if absf(tree.position.x - data.x) >= game.TREE_SPACING:
			tree = game._add_tree(data.kind, data.x, data.rare, data.young)
		tree.restore(data)
		if tree.fertilizer_left > 0:
			fertilizer._boosted.append(tree)
	game.pigsty.restore_bags(saved.sty, saved.guaranteed)
	fertilizer.add_bags(saved.bags)
	# Replay purchases without charging gold, including a bare upper platform.
	var purchases: int = saved.platforms + saved.barrels.size() - game.BARRELS_PER_ROW
	for i in clampi(purchases, 0, game.MAX_PLATFORMS * (game.BARRELS_PER_ROW + 1)):
		game._add_barrel_upgrade()
	for i in game.barrels.size():
		game.barrels[i].restore(saved.barrels[i])
	game._stock_display()
	game.still.restore(saved.station)
	game.pip.restore_delivery(saved.pip, saved.get("pip_next", {}))
	# Reuse the global preference from saves that applied it to unpinned helpers.
	game.hopper.following = saved.follow
	game.crew.gear.restore(game._helpers, saved.get("gear", {}))
	for robot in game._helpers:
		var id: String = robot.get_meta("crew_id")
		if saved.jobs.has(id):
			game.crew.restore_job(id, saved.jobs[id])
		if saved.helpers.has(id):
			robot.position.x = saved.helpers[id]
	game.hopper.restore(saved.get("hopper", {}))
	game.fox_den.lanterns = saved.lanterns
	game.fox_den.stash.assign(saved.stash)
	game.fox_den._prizes.assign(saved.prizes)
	game.fox_den._refresh()
	game._fox_trips.assign(saved.trips)
	for item in saved.pickups:
		if item.has("find"):
			game.fox_den.drop_find(item.find, item.at)
		else:
			_restore_drop(game, item)
	game._camera.pan_to(saved.camera)
	game._camera.follow_robot = saved.tracking

static func _restore_drop(game, item: Dictionary) -> void:
	var scenes := {&"apple": game.still.bottle_scene, &"plum": game.still.plum_bottle_scene,
		&"pear": game.still.pear_bottle_scene}
	var bottle = scenes[item.kind].instantiate()
	bottle.set_meta("stolen_kind", item.kind)
	bottle.crate = game.bottle_crate
	bottle.position = Vector2(item.at.x, 955)
	bottle.z_index = 8
	game.add_child(bottle)
	bottle.mark_full()
	bottle.collected.connect(game._on_bottle_collected.bind(item.kind), CONNECT_ONE_SHOT)
