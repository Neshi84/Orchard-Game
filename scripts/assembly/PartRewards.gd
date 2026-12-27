extends RefCounted

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Attachments = preload("res://scripts/assembly/AttachmentCatalog.gd")
const Inventory = preload("res://scripts/assembly/PartsInventory.gd")

static func eligible(inventory: Inventory, model := "") -> Array[String]:
	if model != "" and not Catalog.MODELS.has(model):
		return []
	var parts := Catalog.parts(model) if model else Catalog.all_parts()
	return parts.filter(func(id): return not inventory.owns(id))

static func pool_for(inventory: Inventory, model := "") -> Array[String]:
	var pool := eligible(inventory, model)
	if model == "" or Catalog.MODELS.has(model):
		for key in Attachments.ITEMS:
			if Attachments.is_reward("attachment/" + key) and key not in inventory.awarded:
				pool.append("attachment/" + key)
	return pool

static func draw(inventory: Inventory, model := "") -> String:
	var pool := pool_for(inventory, model)
	return "" if pool.is_empty() else pool.pick_random()
