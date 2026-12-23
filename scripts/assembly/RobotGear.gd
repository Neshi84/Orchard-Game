extends RefCounted

## Built upgrades belong to a single helper or to the shared parts drawer.
## The permanent crew ID stays the same when a helper gets a nickname.
const ITEMS := {
	"tracks": {"title": "Caterpillar tracks", "model": "", "price": 10, "effect": "Travel 50% faster."},
	"vacuum": {"title": "Steam vacuum", "model": "kettle", "price": 15, "effect": "Gather up to 3 nearby fruits per sweep."},
	"shaker": {"title": "Tree shaker", "model": "rivet", "price": 15, "effect": "Shake ripe fruit loose for Kettle."},
	"twin": {"title": "Twin-cylinder engine", "model": "", "price": 20, "effect": "Run the arm and tools 30% faster."},
	"experimental": {"title": "Experimental engine", "model": "", "price": 20, "effect": "Random bursts of triple speed."}
}
const ENGINES := ["twin", "experimental"]
const PAINTS := {
	"Original": Color.TRANSPARENT, "Cherry": Color("#da3434"), "Lagoon": Color("#19afb1"),
	"Cobalt": Color("#4673d7"), "Leaf": Color("#75ab32"), "Plum": Color("#a765c5"),
	"Honey": Color("#ffb828")
}
const NAME_LIMIT := 16
const TRACK_SPEED := 1.5
const TWIN_SPEED := 1.3

var profiles := {}
var spares := {}

func register(robot: Node2D, model: String) -> void:
	robot.set_meta("model", model)
	profiles[robot.get_meta("crew_id")] = {"nickname": "", "paint": "Original", "parts": []}

func profile(robot: Node2D) -> Dictionary:
	return profiles[robot.get_meta("crew_id")]

func display_name(robot: Node2D) -> String:
	var nickname: String = profile(robot).nickname
	return nickname if nickname else robot.get_meta("crew_id")

func compatible(robot: Node2D, part: String) -> bool:
	return ITEMS.has(part) and ITEMS[part].model in ["", robot.get_meta("model")]

func price(robot: Node2D, part: String) -> int:
	if part in profile(robot).parts or spares.get(part, 0) > 0:
		return 0
	return ITEMS[part].price

static func displaced(parts: Array, part: String) -> String:
	if part in ENGINES:
		for engine in ENGINES:
			if engine != part and engine in parts:
				return engine
	return ""

func toggle(game, robot: Node2D, part: String) -> bool:
	if not compatible(robot, part):
		return false
	var parts: Array = profile(robot).parts
	if part in parts:
		parts.erase(part)
		spares[part] = spares.get(part, 0) + 1
	else:
		var cost := price(robot, part)
		if cost == 0:
			spares[part] -= 1
		elif not game._purchase_upgrade(cost):
			return false
		var old := displaced(parts, part)
		if old:
			parts.erase(old)
			spares[old] = spares.get(old, 0) + 1
		parts.append(part)
	apply_to(robot)
	game.request_save()
	return true

func apply_to(robot: Node2D) -> void:
	var data := profile(robot)
	robot.configure(data.parts, PAINTS[data.paint])

func snapshot() -> Dictionary:
	return {"profiles": profiles.duplicate(true), "spares": spares.duplicate()}

func restore(robots: Array, data: Dictionary) -> void:
	for part in ITEMS:
		spares[part] = maxi(0, data.get("spares", {}).get(part, 0))
	for robot in robots:
		var saved: Dictionary = data.get("profiles", {}).get(robot.get_meta("crew_id"), {})
		var entry := profile(robot)
		entry.nickname = str(saved.get("nickname", "")).strip_edges().left(NAME_LIMIT)
		entry.paint = saved.paint if PAINTS.has(saved.get("paint")) else "Original"
		entry.parts = []
		for part in saved.get("parts", []):
			if compatible(robot, part) and part not in entry.parts and not displaced(entry.parts, part):
				entry.parts.append(part)
		apply_to(robot)
