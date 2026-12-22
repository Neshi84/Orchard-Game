extends RefCounted

signal changed

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const COLUMNS := 4
var cells: Array[String] = []
var mounted := {}
var fresh := {}

func _init() -> void:
	var rows := ceili(Catalog.all_parts().size() / float(COLUMNS))
	cells.resize(rows * COLUMNS)
	cells.fill("")

func owns(id: String) -> bool:
	return not id.is_empty() and (mounted.has(id) or id in cells)

## Fit the reclaimed frame in a single save. Reuse any matching pieces
## already collected before restoration was introduced.
func fit_frame(model: String) -> void:
	for id in Catalog.frame(model):
		var index := cells.find(id)
		if index >= 0:
			cells[index] = ""
		mounted[id] = true
		fresh.erase(id)
	changed.emit()

func receive(id: String) -> bool:
	var index := cells.find("")
	if index < 0 or id not in Catalog.all_parts() or owns(id):
		return false
	cells[index] = id
	fresh[id] = true
	changed.emit()
	return true

func install(id: String, socket: String) -> bool:
	var index := cells.find(id)
	if id.is_empty() or id != socket or index < 0 or mounted.has(socket):
		return false
	cells[index] = ""
	mounted[id] = true
	fresh.erase(id)
	changed.emit()
	return true

func store(id: String, index: int) -> bool:
	if id.is_empty() or index < 0 or index >= cells.size():
		return false
	if mounted.has(id):
		if cells[index] != "":
			return false
		mounted.erase(id)
	else:
		var source := cells.find(id)
		if source == -1 or source == index:
			return false
		cells[source] = cells[index]
	cells[index] = id
	fresh.erase(id)
	changed.emit()
	return true

func restore(saved: Dictionary) -> void:
	var known := Catalog.all_parts()
	mounted.clear()
	cells.fill("")
	fresh.clear()
	for id in saved.get("mounted", []):
		if id in known:
			mounted[id] = true
	var items: Array = saved.get("cells", [])
	for i in mini(items.size(), cells.size()):
		var id: String = items[i]
		if id in known and not owns(id):
			cells[i] = id
			if id in saved.get("fresh", []):
				fresh[id] = true

func snapshot() -> Dictionary:
	return {"mounted": mounted.keys(), "cells": cells.duplicate(), "fresh": fresh.keys()}
