extends Node2D

signal tool_action(action: StringName, at: Vector2)
signal travelling
signal airborne
var _travelled := 0.0

## A frame runs the task supplied by its right arm. Tasks own target
## selection and contact, while the frame owns time, motion and reservations.
const Gear = preload("res://scripts/assembly/RobotGear.gd")
const Attachments = preload("res://scripts/assembly/AttachmentCatalog.gd")
const BeeFlight = preload("res://scripts/robots/BeeFlight.gd")
const Hopper = preload("res://scripts/FruitHopper.gd")
var hopper: Hopper
var crew_id: String
var accept_pickup: Callable
var holding := false
var _waiting := false
var walk_speed: float:
	get: return task.WALK_SPEED

var trees: Array
var has_room: Callable
var claimed: Callable
var covers_tree: Callable
var find_fruit: Callable
var can_collect: Callable
var selected_fruit: StringName
var world_bounds := Vector2(-INF, INF)
var motion := preload("res://scripts/robots/RivetMovement.gd").new()
var task: RefCounted
var attachment := ""
var offhand := ""
var _parts: Array = []
var _paint := Color.TRANSPARENT
var _skin := Gear.ORIGINAL
var _flight: BeeFlight
var _drive_style := "tracks"
var _head_style := Gear.Head.DEFAULT
var _mount_pending := false
var _last_tree: Node2D
var _target: Node2D
var _busy := false
var _search_in := 0.0
var _stride_speed := 1.0
const Artwork = preload("res://scripts/RivetArtwork.gd")
@onready var artwork: Artwork = $Artwork
@onready var _click_area: Control = $ClickArea

func _ready() -> void:
	configure([], Color.TRANSPARENT)

func configure(
	parts: Array, paint: Color, head_style := Gear.Head.DEFAULT, skin := Gear.ORIGINAL, drive_style := "tracks"
) -> void:
	_skin = skin if Gear.SKINS.has(skin) else Gear.ORIGINAL
	_drive_style = drive_style
	_head_style = head_style if _skin == Gear.ORIGINAL else Gear.Head.DEFAULT
	var fitting := Attachments.fitted(parts, Attachments.RIGHT)
	var left := Attachments.fitted(parts, Attachments.LEFT)
	_paint = paint if _skin == Gear.ORIGINAL else Color.TRANSPARENT
	if not task or _parts != parts:
		attachment = fitting
		offhand = left
		_parts = parts.duplicate()
		task = Attachments.definition(fitting).task.new(self)
		_mount_pending = true
		cancel_target()
		_search_in = 0.0
	# Cancel any uncommitted reach immediately. Keep the current tool on
	# screen until the pickup animation has finished and the bucket has folded.
	if not _busy or not _mount_pending:
		_apply_appearance()

func _apply_appearance() -> void:
	# Keep Original's upgrades on the profile. A skin change alone must not
	# rebuild the task, lose a reservation or move anything into the drawer.
	var active := _parts if _skin == Gear.ORIGINAL else _parts.filter(func(part): return Attachments.ITEMS.has(part))
	_stride_speed = Gear.TRACK_SPEED if "tracks" in active else 1.0
	artwork.head.style = _head_style
	if _skin == "bee" and not _flight:
		_flight = BeeFlight.new()
	elif _skin != "bee" and _flight:
		_flight = null
		_set_altitude(0.0)
	var height := 155.0 if _skin == Gear.ORIGINAL and _head_style == Gear.Head.DEFAULT else 181.0
	_click_area.offset_top = _click_area.offset_bottom - height
	artwork.configure(active, _paint, _skin, _drive_style)
	if _mount_pending:
		artwork.mount(Attachments.definition(attachment).visual, "catch" in capabilities())
		_mount_pending = false

func capabilities() -> Array:
	return Attachments.capabilities(attachment, offhand)

func _on_fruit_selected(kind: StringName) -> void:
	selected_fruit = kind
	if not _busy:
		cancel_target()
	_search_in = 0.0

func reserves(fruit: Node2D) -> bool:
	return task.reserves(fruit)

func move_step(delta: float) -> bool:
	var before := position.x
	var moving := motion.walk(self, walk_speed * _stride_speed * artwork.boost.speed * delta)
	_travelled += absf(position.x - before)
	if _travelled >= 72.0:
		_travelled = fmod(_travelled, 72.0)
		if artwork.altitude < 1.0:
			travelling.emit()
	return moving

func cancel_target() -> void:
	_target = null
	if hopper and not holding:
		hopper.cancel(crew_id)

func wake_for_space() -> void:
	if _waiting:
		_waiting = false
		_search_in = 0.0

func take_fruit(fruit: Node2D) -> bool:
	# Vacuum sweeps take extra fruit synchronously. Each needs its own slot.
	if not hopper.has_claim(crew_id) and not hopper.reserve(crew_id):
		return false
	var ground: bool = fruit.is_on_ground()
	var at := fruit.global_position
	if not fruit._get_collected(accept_pickup):
		return false
	if ground:
		tool_action.emit(&"sweep" if attachment == "vacuum" else &"pluck", at)
	return true

func _seek() -> void:
	# Clear even a freed fruit reference before checking capacity or aiming the rig.
	cancel_target()
	if hopper.free_slots <= 0:
		_waiting = true
		return
	_target = task.seek()
	if _target and not (attachment == "shaker" and offhand == ""):
		if not hopper.reserve(crew_id):
			_target = null

func _set_altitude(height: float) -> void:
	artwork.set_altitude(height)
	_click_area.position.y = -height - _click_area.size.y

func _physics_process(delta: float) -> void:
	if not has_room.is_valid():
		return
	var available := not _busy and not _waiting
	if available and (not is_instance_valid(_target) or not task.valid(_target)):
		_search_in -= delta
		if _search_in <= 0.0:
			_seek()
			# Only throttle empty searches. A lost target needs a new search this tick.
			_search_in = 0.0 if _target else task.SEARCH_INTERVAL
	if _flight:
		var arrival := absf(motion.destination - global_position.x) / walk_speed if is_instance_valid(_target) else INF
		var height := _flight.tick(delta, arrival, _busy, artwork.idle.gesture >= 0)
		if artwork.altitude == 0.0 and height > 0.0:
			airborne.emit()
		if height != artwork.altitude:
			_set_altitude(height)
	if not available:
		artwork.boost.tick(delta, false)
		return
	artwork.watch_fruit(_target)
	artwork.boost.tick(delta, _target != null)
	if task.burst(delta) or not _target or move_step(delta) or artwork.boost.launching:
		return
	_busy = true
	artwork.working = true
	_last_tree = _target.get_parent()
	var running := task
	await running.execute(_target)
	cancel_target()
	_busy = false
	artwork.working = false
	if _mount_pending:
		_apply_appearance()
	_search_in = 0.0
