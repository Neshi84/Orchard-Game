extends SceneTree

## Run with godot --headless --path . --script tests/WorkshopTest.gd
const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")
const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")

func _initialize() -> void:
	# Keep the failure exit code if an assertion interrupts the test.
	quit(1)
	if _test_collection() and _test_blueprints():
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
	progress.path = ""
	var parts := progress.inventory
	var built := progress.assembly
	assert(Catalog.MODELS.keys() == ["rivet"])
	assert(not progress.select_blueprint("kettle") and not built.assemble("kettle"))
	assert(not parts.receive("kettle/head"))
	var seen := {}
	for i in 9:
		assert(_fill_order(progress))
		var id := progress.claim_part()
		assert(id != "" and not seen.has(id))
		assert(parts.fresh.has(id) and progress.claim_part() == "")
		seen[id] = true
		if id.begins_with("rivet/") and i % 2 == 0:
			assert(parts.install(id, id))
		assert(not parts.receive(id))
		parts.restore(parts.snapshot())
		assert(parts.owns(id) or id in ["attachment/claw", "attachment/bucket"])
	assert(parts.spares.claw == 1 and parts.spares.bucket == 1 and progress.collection_progress("rivet") == "7/7")
	assert(_fill_order(progress))
	assert(progress.claim_part() == "" and progress.special.finished())
	for id in Catalog.parts("rivet"):
		if parts.mounted.has(id):
			assert(parts.store(id, parts.cells.find("")))
	assert(not parts.install("rivet/left_foot", "rivet/right_foot"))
	assert(not built.assemble("rivet"))
	for id in Catalog.parts("rivet"):
		assert(parts.install(id, id))
	assert(built.assemble("rivet") and built.built.rivet == 1)
	assert(not built.assemble("rivet"))
	assert(Progress.Rewards.eligible(parts) == Catalog.parts("rivet"))
	assert(progress.claim_part() != "" and not progress.special.pending)
	return true

func _test_blueprints() -> bool:
	var progress := Progress.new()
	progress.path = ""
	var parts := progress.inventory
	assert(progress.can_restore_frame() and not progress.select_blueprint("unknown"))
	assert(parts.receive("rivet/body"))
	assert(progress.select_blueprint("rivet"))
	assert(progress.assembly.installed("rivet") == 4 and not parts.cells.has("rivet/body"))
	assert(progress.missing("rivet") == 3 and not progress.can_restore_frame())
	assert(parts.store("rivet/engine", 0))
	for i in 5:
		assert(_fill_order(progress))
		assert(progress.claim_part() != "rivet/engine")
	assert(progress.collection_progress("rivet") == "7/7")
	assert(parts.spares.claw == 1 and parts.spares.bucket == 1 and not progress.has_reward())
	assert(parts.cells[0] == "rivet/engine")
	return true
