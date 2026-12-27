extends RefCounted

## The right arm selects the task. The independent left arm adds a
## capability. Tools with an inventory icon can also be won on orders.
const RIGHT := "right"
const LEFT := "left"
const BASE := {
	"title": "Ground claws", "capabilities": ["gather"],
	"task": preload("res://scripts/robots/GatherTask.gd"), "visual": null
}
const ITEMS := {
	"claw": {
		"slot": RIGHT, "title": "Tree-picking claw", "price": 15,
		"effect": "Reach up and pick one ripe fruit at a time.",
		"capabilities": ["pick"],
		"task": preload("res://scripts/robots/PickingTask.gd"),
		"visual": preload("res://scripts/robots/PickingClaw.gd"),
		"icon": Rect2(1638, 521, 243, 263)
	},
	"shaker": {
		"slot": RIGHT, "title": "Tree shaker", "price": 15,
		"effect": "Shake ripe fruit loose. Add a bucket to catch it.",
		"capabilities": ["shake"],
		"task": preload("res://scripts/robots/PickingTask.gd"), "visual": null
	},
	"vacuum": {
		"slot": RIGHT, "title": "Steam vacuum", "price": 15,
		"effect": "Gather up to 3 fallen fruits per sweep.",
		"capabilities": ["gather", "suction"], "task": BASE.task, "visual": null
	},
	"bucket": {
		"slot": LEFT, "title": "Harvest bucket", "price": 10,
		"effect": "Catch fruit from the shaker or tree-picking claw.",
		"capabilities": ["catch"],
		"icon": Rect2(772, 509, 351, 286)
	}
}

static func definition(id: String) -> Dictionary:
	return ITEMS.get(id, BASE)

static func fitted(parts: Array, slot: String) -> String:
	for part in parts:
		if ITEMS.has(part) and ITEMS[part].slot == slot:
			return part
	return ""

static func capabilities(right: String, left: String) -> Array:
	var result: Array = definition(right).capabilities.duplicate()
	if left:
		result.append_array(ITEMS[left].capabilities)
	return result

static func is_reward(id: String) -> bool:
	return id.begins_with("attachment/") and ITEMS.get(id.get_slice("/", 1), {}).has("icon")
