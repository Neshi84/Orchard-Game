extends RefCounted

const Inventory = preload("res://scripts/assembly/PartsInventory.gd")
const Assembly = preload("res://scripts/assembly/RobotAssembly.gd")
const Rewards = preload("res://scripts/assembly/PartRewards.gd")
const Special = preload("res://scripts/assembly/SpecialOrders.gd")
const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")

var inventory := Inventory.new()
var assembly := Assembly.new(inventory)
var special := Special.new()
var path := "user://workshop.cfg"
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

func claim_part() -> String:
	if not special.finished():
		return ""
	var id := Rewards.draw(inventory, blueprint)
	if id == "":
		return ""
	# Clear before receive emits changed, so one save commits both changes.
	special.clear()
	inventory.receive(id)
	return id

func save() -> bool:
	if path.is_empty():
		return true
	if not writable:
		return false
	var data := ConfigFile.new()
	data.set_value("workshop", "version", 4)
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
	return err == OK

func restore() -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var data := ConfigFile.new()
	if data.load(path) != OK or data.get_value("workshop", "version", 0) not in [1, 2, 3, 4]:
		writable = false
		push_warning("Unrecognized robot progress file")
		return
	if data.get_value("workshop", "version") < 3:
		preload("res://scripts/assembly/LegacyRobots.gd").migrate(data)
	if data.get_value("workshop", "version") < 4:
		preload("res://scripts/assembly/LegacyRobots.gd").unify_upgrades(data)
	legacy_gear = data.get_value("workshop", "legacy_gear", {})
	orchard = data.get_value("orchard", "state", {})
	inventory.restore(data.get_value("workshop", "parts", {}))
	var selected: String = data.get_value("workshop", "blueprint", "")
	blueprint = selected if Catalog.MODELS.has(selected) else "rivet"
	restored_frame = data.get_value("workshop", "restored_frame", "")
	special.restore(data.get_value("workshop", "special", {}))
	var built: Dictionary = data.get_value("workshop", "built", {})
	for model in Catalog.MODELS:
		assembly.built[model] = maxi(0, built.get(model, 0))
