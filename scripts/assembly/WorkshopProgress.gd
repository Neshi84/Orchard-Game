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

func _init() -> void:
	inventory.changed.connect(save)

func claim_part() -> String:
	if not special.finished():
		return ""
	var id := Rewards.draw(inventory)
	if id == "":
		return ""
	# Clear before receive emits changed, so one save commits both changes.
	special.clear()
	inventory.receive(id)
	return id

func save() -> void:
	if path.is_empty():
		return
	var data := ConfigFile.new()
	data.set_value("workshop", "version", 1)
	data.set_value("workshop", "parts", inventory.snapshot())
	data.set_value("workshop", "built", assembly.built)
	data.set_value("workshop", "special", special.snapshot())
	var err := data.save(path + ".tmp")
	if err == OK:
		err = DirAccess.rename_absolute(path + ".tmp", path)
	if err != OK:
		push_error("Could not save robot progress (%s)" % error_string(err))

func restore() -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var data := ConfigFile.new()
	if data.load(path) != OK or data.get_value("workshop", "version", 0) != 1:
		push_warning("Unrecognized robot progress file")
		return
	inventory.restore(data.get_value("workshop", "parts", {}))
	special.restore(data.get_value("workshop", "special", {}))
	var built: Dictionary = data.get_value("workshop", "built", {})
	for model in Catalog.MODELS:
		assembly.built[model] = maxi(0, built.get(model, 0))
