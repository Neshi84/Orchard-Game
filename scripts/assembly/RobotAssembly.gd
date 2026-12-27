extends RefCounted

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Inventory = preload("res://scripts/assembly/PartsInventory.gd")

signal completed(model: String)

var built := {}
var inventory: Inventory

func _init(parts: Inventory) -> void:
	inventory = parts

func installed(model: String) -> int:
	var count := 0
	for id in Catalog.parts(model):
		if inventory.mounted.has(id):
			count += 1
	return count

func ready_to_build(model: String) -> bool:
	return Catalog.MODELS.has(model) and installed(model) == Catalog.MODELS[model].recipe.size()

func assemble(model: String) -> bool:
	if not ready_to_build(model):
		return false
	for id in Catalog.parts(model):
		inventory.mounted.erase(id)
	built[model] = built.get(model, 0) + 1
	inventory.awarded.clear()
	completed.emit(model)
	inventory.changed.emit()
	return true
