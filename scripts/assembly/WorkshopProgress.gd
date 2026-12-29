extends RefCounted

signal saved

const Inventory = preload("res://scripts/assembly/PartsInventory.gd")
const Assembly = preload("res://scripts/assembly/RobotAssembly.gd")
const Rewards = preload("res://scripts/assembly/PartRewards.gd")
const Special = preload("res://scripts/assembly/SpecialOrders.gd")
const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Legacy = preload("res://scripts/assembly/LegacyRobots.gd")

var inventory := Inventory.new()
var assembly := Assembly.new(inventory)
var special := Special.new()
const SAVE_PATH := "user://workshop.cfg"
const VERSIONS := [1, 2, 3, 4, 5, 6]
var path := SAVE_PATH
var orchard: Dictionary = {}
var legacy_gear: Dictionary = {}
var capture: Callable
var writable := true
var blueprint := "rivet"
var restored_frame := ""

func _init() -> void:
	inventory.changed.connect(save)

func can_restore_frame() -> bool:
	return restored_frame.is_empty() and not assembly.built.values().any(func(n): return n > 0)

func select_blueprint(model: String) -> bool:
	if not Catalog.MODELS.has(model):
		return false
	blueprint = model
	if can_restore_frame():
		restored_frame = model
		inventory.fit_frame(model)
	else:
		save()
	return true

func missing(model: String) -> int:
	return Rewards.eligible(inventory, model).size()

func collection_progress(model: String) -> String:
	var total := Catalog.parts(model).size()
	return "%d/%d" % [total - missing(model), total]

func has_reward() -> bool:
	return not Rewards.pool_for(inventory, blueprint).is_empty()

func claim_part(stock: Dictionary[StringName, int]) -> String:
	if not special.pending:
		return ""
	var id := Rewards.draw(inventory, blueprint)
	if id == "" or not special.pending.ship(stock):
		return ""
	# Debit and advance before receive emits changed, so the reward, stock
	# and next request are committed in the same save.
	special.clear()
	inventory.receive(id)
	return id

func save() -> bool:
	if path.is_empty():
		return true
	if not writable:
		return false
	var data := ConfigFile.new()
	data.set_value("workshop", "version", 6)
	if capture.is_valid():
		orchard = capture.call()
	if orchard.is_empty() and not legacy_gear.is_empty():
		data.set_value("workshop", "legacy_gear", legacy_gear)
	data.set_value("orchard", "state", orchard)
	data.set_value("workshop", "parts", inventory.snapshot())
	data.set_value("workshop", "built", assembly.built)
	data.set_value("workshop", "blueprint", blueprint)
	data.set_value("workshop", "restored_frame", restored_frame)
	data.set_value("workshop", "special", special.snapshot())
	var err := data.save(path + ".tmp")
	if err == OK:
		err = DirAccess.rename_absolute(path + ".tmp", path)
	if err != OK:
		push_error("Could not save robot progress (%s)" % error_string(err))
		return false
	saved.emit()
	return true

static func _valid_hopper(hopper: Variant) -> bool:
	if not hopper is Dictionary or not hopper.get("stock") is Dictionary or not hopper.get("cargo") is Dictionary:
		return false
	if not hopper.get("level") is int or not hopper.get("next", 0) is int:
		return false
	if typeof(hopper.get("left", 0.0)) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	for kind in Special.FRUITS:
		var amount = hopper.stock.get(kind, 0)
		if not amount is int or amount < 0:
			return false
	for load in hopper.cargo.values():
		if not load is Array or load.any(func(kind): return kind not in Special.FRUITS):
			return false
	return true

# Read-only menu probe. Older saves may contain just the workshop.
static func can_continue(file: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(file):
		return false
	var data := ConfigFile.new()
	if data.load(file) != OK or data.get_value("workshop", "version", 0) not in VERSIONS:
		return false
	for key in ["parts", "built", "special", "legacy_gear"]:
		if not data.get_value("workshop", key, {}) is Dictionary:
			return false
	var parts: Dictionary = data.get_value("workshop", "parts", {})
	for key in ["cells", "fresh", "mounted", "awarded"]:
		if not parts.get(key, []) is Array:
			return false
	if not parts.get("spares", {}) is Dictionary:
		return false
	var built: Dictionary = data.get_value("workshop", "built", {})
	for count in built.values():
		if not count is int or count < 0:
			return false
	var world = data.get_value("orchard", "state", {})
	if not world is Dictionary:
		return false
	if world.is_empty():
		return data.has_section_key("workshop", "parts") or data.has_section_key("workshop", "built")
	if data.get_value("workshop", "version") >= 5 and not _valid_hopper(world.get("hopper")):
		return false
	if not world.has_all(["gold","stock","deliveries","stars","rare","order","offers",
			"trees","sty","guaranteed","bags","platforms","barrels","station","pip","follow",
			"jobs","helpers","lanterns","stash","prizes","trips","pickups","camera"]):
		return false
	for key in ["stock", "order", "station", "pip", "jobs", "helpers"]:
		if not world[key] is Dictionary:
			return false
	for key in ["trees", "barrels", "offers", "pickups", "trips", "stash", "prizes"]:
		if not world[key] is Array:
			return false
	for tree in world.trees:
		if not tree is Dictionary or not tree.has_all(["kind","x","rare","young","growth","boost","next","fruit"]):
			return false
		if tree.kind not in [&"apple", &"plum", &"pear"] or not tree.fruit is Array:
			return false
	for order in world.offers + ([] if world.order.is_empty() else [world.order]):
		if not order is Dictionary or not order.has_all(["needs","title","bonus","customer","welcome"]):
			return false
	for item in world.barrels:
		if not item is Dictionary or not item.has_all(["amount","kind","state"]):
			return false
	return world.gold is int and world.barrels.size() >= 3

func restore() -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var data := ConfigFile.new()
	if data.load(path) != OK or data.get_value("workshop", "version", 0) not in VERSIONS:
		writable = false
		push_warning("Unrecognized robot progress file")
		return
	if data.get_value("workshop", "version") < 3:
		Legacy.migrate(data)
	if data.get_value("workshop", "version") < 4:
		Legacy.unify_upgrades(data)
	legacy_gear = data.get_value("workshop", "legacy_gear", {})
	orchard = data.get_value("orchard", "state", {})
	# A workshop-only edit can save the migrated state before Game installs
	# its snapshot callback. Give that first v5 write a valid station too.
	if not orchard.is_empty() and data.get_value("workshop", "version") < 5:
		orchard.hopper = {"level": 1, "stock": {}, "cargo": {}}
	if not orchard.is_empty() and not _valid_hopper(orchard.get("hopper")):
		writable = false
		orchard = {}
		push_warning("Could not read saved hopper inventory")
		return
	inventory.restore(data.get_value("workshop", "parts", {}))
	var selected: String = data.get_value("workshop", "blueprint", "")
	blueprint = selected if Catalog.MODELS.has(selected) else "rivet"
	restored_frame = data.get_value("workshop", "restored_frame", "")
	special.restore(data.get_value("workshop", "special", {}), data.get_value("workshop", "version") < 6)
	var built: Dictionary = data.get_value("workshop", "built", {})
	for model in Catalog.MODELS:
		assembly.built[model] = maxi(0, built.get(model, 0))
