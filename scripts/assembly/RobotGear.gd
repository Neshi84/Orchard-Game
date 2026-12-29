extends RefCounted

## Built upgrades belong to a single helper or to the shared parts drawer.
## The permanent crew ID stays the same when a helper gets a nickname.
const Head = preload("res://scripts/robots/RivetHead.gd")
const RivetSkin = preload("res://scripts/robots/RivetSkin.gd")
const Attachments = preload("res://scripts/assembly/AttachmentCatalog.gd")
const Inventory = preload("res://scripts/assembly/PartsInventory.gd")
static var ITEMS := Attachments.ITEMS.merged({
	"tracks": {"title": "Travel upgrade", "price": 10, "effect": "Travel 50% faster."},
	"twin": {"title": "Twin-cylinder engine", "price": 20, "effect": "Run the arm and tools 30% faster."},
	"experimental": {"title": "Experimental engine", "price": 20, "effect": "Random bursts of triple speed."}
})
const ENGINES := ["twin", "experimental"]
const ORIGINAL := RivetSkin.ORIGINAL
const SKINS := RivetSkin.NAMES
const DRIVE_STYLES := {"tracks": "Tracks", "wheels": "Wheels"}
const PAINTS := {
	"Original": Color.TRANSPARENT, "Cherry": Color("#da3434"), "Lagoon": Color("#19afb1"),
	"Cobalt": Color("#4673d7"), "Leaf": Color("#75ab32"), "Plum": Color("#a765c5"),
	"Honey": Color("#ffb828")
}
const NAME_LIMIT := 16
const TRACK_SPEED := 1.5
const TWIN_SPEED := 1.3

var inventory: Inventory
var profiles := {}
var spares: Dictionary:
	get: return inventory.spares

func register(robot: Node2D, model: String) -> void:
	robot.set_meta("model", model)
	profiles[robot.get_meta("crew_id")] = {
		"nickname": "", "skin": ORIGINAL, "paint": "Original", "head": Head.DEFAULT, "drive_style": "tracks", "parts": []
	}

func profile(robot: Node2D) -> Dictionary:
	return profiles[robot.get_meta("crew_id")]

func display_name(robot: Node2D) -> String:
	var nickname: String = profile(robot).nickname
	return nickname if nickname else robot.get_meta("crew_id")

func tool_name(robot: Node2D) -> String:
	var parts: Array = profile(robot).parts
	var tool := Attachments.fitted(parts, Attachments.RIGHT)
	var label: String = Attachments.definition(tool).title
	if "bucket" in parts:
		label = (label if tool else "Ground claw") + " + bucket"
	return label

func price(robot: Node2D, part: String) -> int:
	if part in profile(robot).parts or spares.get(part, 0) > 0:
		return 0
	return ITEMS[part].price

static func displaced(parts: Array, part: String) -> String:
	if Attachments.ITEMS.has(part):
		var current := Attachments.fitted(parts, ITEMS[part].slot)
		return "" if current == part else current
	if part in ENGINES:
		for engine in ENGINES:
			if engine != part and engine in parts:
				return engine
	return ""

static func can_fit(skin: String, part: String) -> bool:
	return ITEMS.has(part) if skin == ORIGINAL else Attachments.ITEMS.has(part)

func toggle(game, robot: Node2D, part: String) -> bool:
	if not can_fit(profile(robot).skin, part):
		return false
	var parts: Array = profile(robot).parts
	if part in parts:
		parts.erase(part)
		spares[part] = spares.get(part, 0) + 1
	else:
		var cost := price(robot, part)
		if cost == 0:
			spares[part] -= 1
			inventory.fresh.erase("attachment/" + part)
		elif not game._purchase_upgrade(cost):
			return false
		var old := displaced(parts, part)
		if old:
			parts.erase(old)
			spares[old] = spares.get(old, 0) + 1
		parts.append(part)
	apply_to(robot)
	inventory.changed.emit()
	return true

func set_skin(robot: Node2D, skin: String) -> bool:
	var data := profile(robot)
	if not SKINS.has(skin) or data.skin == skin:
		return false
	data.skin = skin
	apply_to(robot)
	return true

func set_head(robot: Node2D, style: String) -> bool:
	if profile(robot).skin != ORIGINAL or not Head.STYLES.has(style):
		return false
	profile(robot).head = style
	apply_to(robot)
	return true

func set_drive_style(robot: Node2D, style: String) -> bool:
	var data := profile(robot)
	if data.skin != ORIGINAL or not DRIVE_STYLES.has(style) or data.drive_style == style:
		return false
	data.drive_style = style
	apply_to(robot)
	return true

func set_paint(robot: Node2D, paint: String) -> bool:
	if profile(robot).skin != ORIGINAL or not PAINTS.has(paint):
		return false
	profile(robot).paint = paint
	apply_to(robot)
	return true

func apply_to(robot: Node2D) -> void:
	var data := profile(robot)
	robot.configure(data.parts, PAINTS[data.paint], data.head, data.skin, data.drive_style)

func snapshot() -> Dictionary:
	return {"profiles": profiles.duplicate(true)}

func restore(robots: Array, data: Dictionary) -> void:
	for robot in robots:
		var saved: Dictionary = data.get("profiles", {}).get(robot.get_meta("crew_id"), {})
		var entry := profile(robot)
		entry.nickname = str(saved.get("nickname", "")).strip_edges().left(NAME_LIMIT)
		entry.skin = saved.skin if SKINS.has(saved.get("skin")) else ORIGINAL
		entry.paint = saved.paint if PAINTS.has(saved.get("paint")) else "Original"
		entry.head = saved.head if Head.STYLES.has(saved.get("head")) else Head.DEFAULT
		entry.drive_style = saved.drive_style if DRIVE_STYLES.has(saved.get("drive_style")) else "tracks"
		entry.parts = []
		for part in saved.get("parts", []):
			if ITEMS.has(part) and part not in entry.parts and not displaced(entry.parts, part):
				entry.parts.append(part)
		apply_to(robot)
