extends SceneTree

## Run with godot --headless --path . --script tests/WorkshopTest.gd
const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")
const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")

func _initialize() -> void:
	# Keep the failure exit code if an assertion interrupts the test.
	quit(1)
	if _test_collection():
		print("Workshop tests passed")
		quit(0)

func _fill_order(progress: Progress) -> bool:
	var orders := progress.special
	var threshold := orders.threshold
	assert(threshold >= 5 and threshold <= 8)
	for i in threshold - 1:
		orders.regular_shipped()
		assert(not orders.pending and orders.regular_count == i + 1)
	orders.regular_shipped()
	assert(orders.pending.special and orders.regular_count == 0)
	assert(orders.pending.quantity >= 50 and orders.pending.quantity <= 70)
	assert(not orders.collect(&"apple"))
	orders.accepted = true
	assert(progress.claim_part() == "")
	for kind in orders.pending.needs:
		for i in orders.pending.needs[kind]:
			assert(orders.collect(kind))
		assert(not orders.collect(kind))
		orders.restore(orders.snapshot())
	return orders.finished()

func _test_collection() -> bool:
	var progress := Progress.new()
	progress.path = "" # Never touch the player's save.
	var parts := progress.inventory
	var built := progress.assembly
	var seen := {}
	for i in Catalog.all_parts().size():
		assert(_fill_order(progress))
		var id := progress.claim_part()
		assert(id != "" and not seen.has(id))
		assert(parts.fresh.has(id) and progress.claim_part() == "")
		seen[id] = true
		if i % 2 == 0:
			assert(parts.install(id, id))
		assert(not parts.receive(id))
		parts.restore(parts.snapshot())
		assert(parts.owns(id))
	assert(_fill_order(progress))
	assert(progress.claim_part() == "" and progress.special.finished())
	for id in Catalog.parts("kettle"):
		if parts.mounted.has(id):
			assert(parts.store(id, parts.cells.find("")))
	assert(not parts.install("kettle/head", "rivet/head"))
	assert(not parts.install("kettle/left_foot", "kettle/right_foot"))
	assert(not built.assemble("kettle"))
	for id in Catalog.parts("kettle"):
		assert(parts.install(id, id))
	assert(built.assemble("kettle") and built.built.kettle == 1)
	assert(not built.assemble("kettle"))
	assert(Progress.Rewards.eligible(parts) == Catalog.parts("kettle"))
	assert(progress.claim_part().begins_with("kettle/"))
	assert(not progress.special.pending)
	for id in Catalog.parts("rivet"):
		assert(parts.owns(id))
	return true
