extends RefCounted

signal changed
signal part_moved

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Attachments = preload("res://scripts/assembly/AttachmentCatalog.gd")
var spares := {}
var awarded: Array[String] = []
const COLUMNS := 4
var cells: Array[String] = []
var mounted := {}
var fresh := {}

func _init() -> void:
	for key in Attachments.ITEMS:
		spares[key] = 0
	# Leave room for both sets of legacy parts when merging blueprints.
	cells.resize(4 * COLUMNS)
	cells.fill("")

func owns(id: String) -> bool:
	return not id.is_empty() and (mounted.has(id) or id in cells)

## Fit the reclaimed frame in a single save. Reuse any matching pieces
## already collected before restoration was introduced.
func fit_frame(model: String) -> void:
	for id in Catalog.frame(model):
		if mounted.has(id):
			continue
		var index := cells.find(id)
		if index >= 0:
			cells[index] = ""
		mounted[id] = true
		fresh.erase(id)
	changed.emit()

func receive(id: String) -> bool:
	if Attachments.is_reward(id):
		var key := id.get_slice("/", 1)
		if key in awarded:
			return false
		spares[key] = spares.get(key, 0) + 1
		awarded.append(key)
		fresh[id] = true
		changed.emit()
		return true
	var index := cells.find("")
	if index < 0 or id not in Catalog.all_parts() or owns(id):
		return false
	cells[index] = id
	fresh[id] = true
	changed.emit()
	return true

func install(id: String, socket: String, source := -1) -> bool:
	var index := source if source >= 0 else cells.find(id)
	if id.is_empty() or id != socket or index < 0 or index >= cells.size() or cells[index] != id or mounted.has(socket):
		return false
	cells[index] = ""
	mounted[id] = true
	fresh.erase(id)
	part_moved.emit()
	changed.emit()
	return true

func store(id: String, index: int, source := -1) -> bool:
	if id.is_empty() or index < 0 or index >= cells.size():
		return false
	# A migrated copy in the drawer can share its ID with a fitted part.
	if source < 0 and mounted.has(id):
		if cells[index] != "":
			return false
		mounted.erase(id)
	else:
		if source < 0:
			source = cells.find(id)
		if source < 0 or source >= cells.size() or cells[source] != id or source == index:
			return false
		cells[source] = cells[index]
	cells[index] = id
	fresh.erase(id)
	part_moved.emit()
	changed.emit()
	return true

func restore(saved: Dictionary) -> void:
	var known := Catalog.all_parts()
	mounted.clear()
	cells.fill("")
	fresh.clear()
	spares.clear()
	for key in saved.get("spares", {}):
		spares[key] = maxi(0, saved.spares[key])
	awarded.clear()
	for key in Attachments.ITEMS:
		if not spares.has(key):
			spares[key] = 0
		if key in saved.get("awarded", []):
			awarded.append(key)
		if "attachment/" + key in saved.get("fresh", []):
			fresh["attachment/" + key] = true
	for id in saved.get("mounted", []):
		if id in known:
			mounted[id] = true
	var items: Array = saved.get("cells", [])
	for i in mini(items.size(), cells.size()):
		var id: String = items[i]
		if id in known:
			cells[i] = id
			if id in saved.get("fresh", []):
				fresh[id] = true

func snapshot() -> Dictionary:
	return {"mounted": mounted.keys(), "cells": cells.duplicate(), "fresh": fresh.keys(),
		"spares": spares.duplicate(), "awarded": awarded.duplicate()}
