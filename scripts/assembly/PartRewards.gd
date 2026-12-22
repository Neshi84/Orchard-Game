extends RefCounted

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Inventory = preload("res://scripts/assembly/PartsInventory.gd")

static func eligible(inventory: Inventory, model := "") -> Array[String]:
	if model != "" and not Catalog.MODELS.has(model):
		return []
	var parts := Catalog.parts(model) if model else Catalog.all_parts()
	return parts.filter(func(id): return not inventory.owns(id))

static func draw(inventory: Inventory, model := "") -> String:
	var pool := eligible(inventory, model)
	return "" if pool.is_empty() else pool.pick_random()
