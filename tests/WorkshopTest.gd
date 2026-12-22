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

func _test_blueprints() -> bool:
	for model in Catalog.MODELS:
		var progress := Progress.new()
		progress.path = ""
		var parts := progress.inventory
		var other := "rivet" if model == "kettle" else "kettle"
		assert(progress.can_restore_frame())
		assert(not progress.select_blueprint("unknown"))
		assert(progress.select_blueprint(model))
		assert(progress.assembly.installed(model) == 4)
		assert(progress.missing(model) == 3 and not progress.can_restore_frame())
		# A loose part from the starter frame cannot roll again.
		var engine: String = model + "/engine"
		assert(parts.store(engine, 0))
		assert(progress.select_blueprint(other) and progress.missing(other) == 7)
		assert(_fill_order(progress))
		var saved := progress.claim_part()
		assert(saved.begins_with(other + "/"))
		assert(progress.select_blueprint(model))
		assert(progress.assembly.installed(model) == 3 and parts.cells[0] == engine)
		for i in 3:
			assert(_fill_order(progress))
			var id := progress.claim_part()
			assert(id.begins_with(model + "/") and id != engine)
			assert(progress.missing(model) == 2 - i)
		assert(progress.collection_progress(model) == "7/7")
		assert(_fill_order(progress))
		assert(progress.claim_part() == "" and progress.special.finished())
		assert(progress.select_blueprint(other))
		assert(progress.claim_part().begins_with(other + "/") and parts.owns(saved))
		assert(progress.select_blueprint(model))
		for id in Catalog.parts(model):
			if not parts.mounted.has(id):
				assert(parts.install(id, id))
		assert(progress.assembly.assemble(model))
		assert(progress.missing(model) == 7 and not progress.can_restore_frame())
		assert(_fill_order(progress) and progress.claim_part().begins_with(model + "/"))

	var migrated := Progress.new()
	migrated.path = ""
	assert(migrated.inventory.receive("kettle/body"))
	assert(migrated.inventory.receive("rivet/head"))
	assert(migrated.select_blueprint("kettle"))
	assert(migrated.inventory.mounted.has("kettle/body"))
	assert(not migrated.inventory.cells.has("kettle/body"))
	assert(migrated.inventory.owns("rivet/head"))
	return true
