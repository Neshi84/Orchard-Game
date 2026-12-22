extends RefCounted

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Inventory = preload("res://scripts/assembly/PartsInventory.gd")

static func eligible(inventory: Inventory) -> Array[String]:
	return Catalog.all_parts().filter(func(id): return not inventory.owns(id))

static func draw(inventory: Inventory) -> String:
	var pool := eligible(inventory)
	return "" if pool.is_empty() else pool.pick_random()
