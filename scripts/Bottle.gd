extends Area2D

signal collected

const BottleCrate = preload("res://scripts/BottleCrate.gd")
const STORED_SCALE := Vector2(0.65, 0.65)

var crate: BottleCrate

@onready var sprite: Sprite2D = $Sprite2D
@onready var mouth: Marker2D = $Mouth

func _ready() -> void:
	input_event.connect(_on_input_event)

func set_fill_level(level: float) -> void:
	(sprite.material as ShaderMaterial).set_shader_parameter("fill_level", level)

func mark_full() -> void:
	set_fill_level(1.0)
	input_pickable = true

func foot_offset() -> float:
	return (sprite.transform * Vector2(0, sprite.get_rect().end.y)).y

func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if not input_pickable:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		input_pickable = false
		if has_meta("stolen_kind"):
			set_meta("redeemed", true)
		var tween := create_tween()
		if is_instance_valid(crate) and crate.dock:
			# A recovered drop is already credited. Keep it out of the packing count.
			tween.tween_property(self, "position:y", position.y - 24.0, 0.18).set_trans(Tween.TRANS_SINE)
			tween.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
			tween.tween_callback(queue_free)
		elif is_instance_valid(crate):
			var slot := crate.reserve_slot(self)
			var opening := slot.global_position - Vector2(0.0, 14.0)
			tween.tween_method(_fly_to_crate.bind(global_position, opening, scale), 0.0, 1.0, 0.36)
			tween.tween_callback(_settle_in_slot.bind(slot))
		else:
			tween.tween_property(self, "scale", Vector2.ZERO, 0.15)
			tween.tween_callback(queue_free)
		collected.emit()

func drop_into_crate() -> void:
	var drop := create_tween()
	var fall := drop.tween_property(self, "global_position", crate.opening.global_position, 0.28)
	fall.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.parallel().tween_property(self, "global_scale", STORED_SCALE, 0.28)
	drop.tween_callback(_arrive_from_conveyor)

func _arrive_from_conveyor() -> void:
	_settle_in_slot(crate.reserve_slot(self))
	collected.emit()

func _settle_in_slot(slot: Marker2D) -> void:
	crate.store_bottle(self, slot)
	create_tween().tween_property(self, "position", Vector2.ZERO, 0.12)

func _fly_to_crate(progress: float, start: Vector2, opening: Vector2, start_scale: Vector2) -> void:
	var arc := sin(progress * PI)
	global_position = start.lerp(opening, progress) - Vector2(0.0, 52.0 * arc)
	scale = start_scale.lerp(STORED_SCALE, progress)
	rotation = 0.2 * arc
