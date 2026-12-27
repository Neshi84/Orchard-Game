extends RefCounted

const Attachments = preload("res://scripts/assembly/AttachmentCatalog.gd")

# Slot centers in blueprint coordinates. A model can provide its own recipe.
const STANDARD := {
	"head": Vector2(318, 84), "body": Vector2(318, 238),
	"left_hand": Vector2(111, 238), "right_hand": Vector2(525, 238),
	"left_foot": Vector2(215, 391), "right_foot": Vector2(421, 391),
	"engine": Vector2(111, 84)
}
const FRAME := ["body", "engine", "left_foot", "right_foot"]
const MODELS := {
	"rivet": {"name": "Rivet", "scene": preload("res://scenes/Rivet.tscn"),
		"job": "Starts with two ground claws", "frame": FRAME,
		"recipe": STANDARD, "accent": Color("#ff7762")}
}

static func parts(model: String) -> Array[String]:
	var result: Array[String] = []
	for slot in MODELS[model].recipe:
		result.append(model + "/" + slot)
	return result

static func all_parts() -> Array[String]:
	var result: Array[String] = []
	for model in MODELS:
		result.append_array(parts(model))
	return result

static func frame(model: String) -> Array[String]:
	var result: Array[String] = []
	for slot in MODELS[model].get("frame", []):
		if MODELS[model].recipe.has(slot):
			result.append(model + "/" + slot)
	return result

static func part_name(id: String) -> String:
	var part := id.get_slice("/", 1).replace("_hand", "_arm").replace("_foot", "_leg")
	return "Small steam engine" if part == "engine" else part.replace("_", " ").capitalize()

static func describe(id: String) -> String:
	if Attachments.is_reward(id):
		return Attachments.ITEMS[id.get_slice("/", 1)].title
	return "%s · %s" % [MODELS[id.get_slice("/", 0)].name, part_name(id)]
