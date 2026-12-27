extends RefCounted

## Versions 1 and 2 keyed each crew member by model and build number.
## Map all three tables together before the game registers its new crew.
static func migrate(data: ConfigFile) -> void:
	var counts: Dictionary = data.get_value("workshop", "built", {})
	var kettles := maxi(counts.get("kettle", 0), 0)
	var rivets := maxi(counts.get("rivet", 0), 0)
	data.set_value("workshop", "built", {"rivet": kettles + rivets})
	data.set_value("workshop", "blueprint", "rivet")
	if data.get_value("workshop", "restored_frame", "") == "kettle":
		data.set_value("workshop", "restored_frame", "rivet")
	var parts: Dictionary = data.get_value("workshop", "parts", {})
	_merge_parts(parts)
	data.set_value("workshop", "parts", parts)

	var orchard: Dictionary = data.get_value("orchard", "state", {})
	# The two starters come first. Additional collectors precede additional pickers.
	var ids := ["Kettle 1", "Rivet 1"]
	for i in kettles:
		ids.append("Kettle %d" % (i + 2))
	for i in rivets:
		ids.append("Rivet %d" % (i + 2))
	var profiles := {}
	var jobs := {}
	var positions := {}
	var gear: Dictionary = orchard.get("gear", {})
	for i in ids.size():
		var old: String = ids[i]
		var key := "Rivet %d" % (i + 1)
		var profile: Dictionary = gear.get("profiles", {}).get(old, {}).duplicate(true)
		profile["attachment"] = "claw" if old.begins_with("Rivet ") else ""
		profiles[key] = profile
		if orchard.get("jobs", {}).has(old):
			jobs[key] = orchard.jobs[old]
		if orchard.get("helpers", {}).has(old):
			positions[key] = orchard.helpers[old]
	gear["profiles"] = profiles
	if orchard.is_empty():
		# Workshop-only saves predate the world snapshot.
		data.set_value("workshop", "legacy_gear", gear)
	else:
		orchard["gear"] = gear
		orchard["helpers"] = positions
		orchard["jobs"] = jobs
		data.set_value("orchard", "state", orchard)

static func _merge_parts(parts: Dictionary) -> void:
	# Both blueprints could own the same socket. Put the second copy in
	# the drawer for the next build, even when both were already mounted.
	var mounted := []
	var cells: Array = parts.get("cells", []).duplicate()
	var fresh := []
	for i in cells.size():
		cells[i] = str(cells[i]).replace("kettle/", "rivet/")
	for id in parts.get("fresh", []):
		fresh.append(id.replace("kettle/", "rivet/"))
	for id in parts.get("mounted", []):
		var key: String = id.replace("kettle/", "rivet/")
		if key not in mounted:
			mounted.append(key)
		elif "" in cells:
			cells[cells.find("")] = key
		else:
			cells.append(key)
	parts["mounted"] = mounted
	parts["cells"] = cells
	parts["fresh"] = fresh

## Before v4 a shaker sat on top of a tree claw. Keep the working tool
## fitted and put its former prerequisite in the drawer exactly once.
static func unify_upgrades(data: ConfigFile) -> void:
	var orchard: Dictionary = data.get_value("orchard", "state", {})
	var gear: Dictionary = orchard.get("gear", data.get_value("workshop", "legacy_gear", {}))
	var inventory: Dictionary = data.get_value("workshop", "parts", {})
	var spares: Dictionary = gear.get("spares", {}).duplicate()
	for key in inventory.get("attachments", {}):
		spares[key] = spares.get(key, 0) + maxi(0, inventory.attachments[key])
	for profile in gear.get("profiles", {}).values():
		var parts: Array = profile.get("parts", []).duplicate()
		if profile.get("attachment", "") == "claw":
			if "shaker" in parts or "vacuum" in parts:
				spares["claw"] = spares.get("claw", 0) + 1
			else:
				parts.append("claw")
		# Original shakers included a bucket. Respect an explicit empty slot.
		if profile.get("offhand", "bucket" if "shaker" in parts else "") == "bucket":
			parts.append("bucket")
		profile["parts"] = parts
		profile.erase("attachment")
		profile.erase("offhand")
	inventory.erase("attachments")
	inventory["spares"] = spares
	data.set_value("workshop", "parts", inventory)
	gear.erase("spares")
	if not orchard.is_empty():
		orchard["gear"] = gear
		data.set_value("orchard", "state", orchard)
	elif not gear.is_empty():
		data.set_value("workshop", "legacy_gear", gear)
