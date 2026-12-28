extends Node2D

## A frame runs the task supplied by its right arm. Tasks own target
## selection and contact, while the frame owns time, motion and reservations.
const Gear = preload("res://scripts/assembly/RobotGear.gd")
const Attachments = preload("res://scripts/assembly/AttachmentCatalog.gd")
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
var _head_style := Gear.Head.DEFAULT
var _mount_pending := false
var _last_tree: Node2D
var _target: Node2D
var _busy := false
var _search_in := 0.0
var _stride_speed := 1.0
const Artwork = preload("res://scripts/RivetArtwork.gd")
@onready var artwork: Artwork = $Artwork

func _ready() -> void:
	configure([], Color.TRANSPARENT)

func configure(parts: Array, paint: Color, head_style := Gear.Head.DEFAULT, skin := Gear.ORIGINAL) -> void:
	_skin = skin if Gear.SKINS.has(skin) else Gear.ORIGINAL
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
		_target = null
		_search_in = 0.0
	# Cancel any uncommitted reach immediately. Keep the current tool on
	# screen until it has finished carrying fruit and folded the bucket.
	if not _busy or not _mount_pending:
		_apply_appearance()

func _apply_appearance() -> void:
	# Keep Original's upgrades on the profile. A skin change alone must not
	# rebuild the task, lose a reservation or move anything into the drawer.
	var active := _parts if _skin == Gear.ORIGINAL else _parts.filter(func(part): return Attachments.ITEMS.has(part))
	_stride_speed = Gear.TRACK_SPEED if "tracks" in active else 1.0
	artwork.head.style = _head_style
	$ClickArea.offset_top = -155.0 if _skin == Gear.ORIGINAL and _head_style == Gear.Head.DEFAULT else -181.0
	artwork.configure(active, _paint, _skin)
	if _mount_pending:
		artwork.mount(Attachments.definition(attachment).visual, "catch" in capabilities())
		_mount_pending = false

func capabilities() -> Array:
	return Attachments.capabilities(attachment, offhand)

func _on_fruit_selected(kind: StringName) -> void:
	selected_fruit = kind
	if not _busy:
		_target = null
	_search_in = 0.0

func reserves(fruit: Node2D) -> bool:
	return task.reserves(fruit)

func move_step(delta: float) -> bool:
	return motion.walk(self, walk_speed * _stride_speed * artwork.boost.speed * delta)

func _physics_process(delta: float) -> void:
	if not has_room.is_valid():
		return
	if _busy:
		artwork.boost.tick(delta, false)
		return
	if not is_instance_valid(_target) or not task.valid(_target):
		_target = null
		_search_in -= delta
		if _search_in <= 0.0:
			_target = task.seek()
			_search_in = task.SEARCH_INTERVAL
	artwork.watch_fruit(_target)
	artwork.boost.tick(delta, _target != null)
	if task.burst(delta) or not _target or move_step(delta) or artwork.boost.launching:
		return
	_busy = true
	artwork.working = true
	_last_tree = _target.get_parent()
	var running := task
	await running.execute(_target)
	_target = null
	_busy = false
	artwork.working = false
	if _mount_pending:
		_apply_appearance()
	_search_in = 0.0
