extends Node2D

const PackingDock = preload("res://scripts/PackingDock.gd")
@export var warehouse: Node2D
var dock: PackingDock
var _next_slot := 0

@onready var slots: Node2D = $Slots
@onready var opening: Marker2D = $Opening
@onready var in_transit: Node2D = $InTransit

func show_clockwork_crate() -> void:
	$Sprite2D.hide()
	$FrontSlats.hide()
	$Clockwork.show()

func install_dock(count: int) -> void:
	$Sprite2D.hide()
	$FrontSlats.hide()
	_clear_container(in_transit)
	for slot in slots.get_children():
		_clear_container(slot)
	dock = PackingDock.new()
	dock.position = Vector2(12, 26)
	add_child(dock)
	dock.setup(count, warehouse)
	$Inspect.position = Vector2(-48, -51)
	$Inspect.size = Vector2(120, 77)

func reserve_slot(bottle: Node2D) -> Marker2D:
	var slot := slots.get_child(_next_slot) as Marker2D
	_next_slot = (_next_slot + 1) % slots.get_child_count()
	bottle.reparent(in_transit)
	return slot

func store_bottle(bottle: Node2D, slot: Marker2D) -> void:
	for previous in slot.get_children():
		previous.hide()
		previous.queue_free()
	bottle.reparent(slot)
	bottle.z_index = 0

func show_stock(stock: Dictionary[StringName, int], scenes: Dictionary) -> void:
	if dock:
		return
	# A pickup already counts while it flies into the crate. Replace those
	# visuals too, so a late arrival cannot put a shipped item back on display.
	_clear_container(in_transit)
	for slot in slots.get_children():
		_clear_container(slot)
	_next_slot = 0
	# Show one of each remaining variety before filling any spare slots.
	for layer in slots.get_child_count():
		for kind in stock:
			if stock[kind] <= layer:
				continue
			var item = scenes[kind].instantiate()
			slots.get_child(_next_slot).add_child(item)
			item.set_fill_level(1.0)
			item.scale = item.STORED_SCALE
			item.z_index = 0
			_next_slot = (_next_slot + 1) % slots.get_child_count()
			if _next_slot == 0:
				return

func _clear_container(container: Node) -> void:
	for bottle in container.get_children():
		container.remove_child(bottle)
		bottle.queue_free()
