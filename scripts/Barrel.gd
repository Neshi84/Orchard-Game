extends Area2D

## Node hierarchy expected:
##   Barrel (Area2D)
##   ├── Visual (Node2D)
##   ├── CollisionShape2D
##   └── Label            -- optional, shows "current / capacity"

signal became_full
signal ready_to_empty
signal emptied(amount)

enum State { ACCEPTING, FERMENTING, READY }

const FRUIT_COLORS := {&"apple": Color("#ff3545"), &"plum": Color("#aa5aff"), &"pear": Color("#b4e52e")}

@export var capacity: int = 6
@export var ferment_time: float = 8.0
@export var pulse_scale: float = 1.08
@export var pulse_speed: float = 0.6

var state: State = State.ACCEPTING
var current_amount: int = 0
var accept_batch: Callable
var _batch_fruit_kind: StringName
var _shake_tween: Tween
var _pulse_tween: Tween
var _lid_tween: Tween
var _timer: SceneTreeTimer

@onready var visual: Node2D = $Visual
@onready var lid: Node2D = $Visual/Lid
@onready var rim_point: Marker2D = $Visual/RimPoint
@onready var liquid: Polygon2D = $Visual/Liquid
@onready var fruit_icon: Panel = $Visual/FruitIcon
@onready var tumble_sound: AudioStreamPlayer = $TumbleSound
@onready var _visual_rest_position: Vector2 = visual.position
@onready var _visual_rest_scale: Vector2 = visual.scale
@onready var _lid_rest_y: float = lid.position.y
@onready var label: Label = get_node_or_null("Label")

func _ready() -> void:
	input_event.connect(_on_input_event)
	_update_label()

## Accept only fruit that matches the first fruit in this batch.
func add_fruit(fruit_kind: StringName, fruit_texture: Texture2D) -> bool:
	if not can_accept_fruit(fruit_kind):
		return false
	if current_amount == 0:
		_batch_fruit_kind = fruit_kind
		fruit_icon.set_fruit(fruit_kind)

	current_amount += 1
	_update_label()
	_shake()
	tumble_sound.play()
	if current_amount >= capacity:
		_start_fermenting()
	return true

func can_accept_fruit(fruit_kind: StringName) -> bool:
	return state == State.ACCEPTING and current_amount < capacity and (
		current_amount == 0 or fruit_kind == _batch_fruit_kind
	)

func _shake() -> void:
	if _shake_tween and _shake_tween.is_running():
		_shake_tween.kill()

	_shake_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_shake_tween.tween_property(visual, "position", _visual_rest_position + Vector2(-6, 0), 0.04)
	_shake_tween.tween_property(visual, "position", _visual_rest_position + Vector2(5, 0), 0.06)
	_shake_tween.tween_property(visual, "position", _visual_rest_position + Vector2(-3, 0), 0.06)
	_shake_tween.tween_property(visual, "position", _visual_rest_position, 0.06)

func _update_label() -> void:
	if label:
		label.text = "%d / %d" % [current_amount, capacity]

func snapshot() -> Dictionary:
	return {"amount": current_amount, "kind": _batch_fruit_kind, "state": state,
		"left": _timer.time_left if _timer else 0.0}

func restore(data: Dictionary) -> void:
	current_amount = data.amount
	_batch_fruit_kind = data.kind
	_update_label()
	if current_amount > 0:
		fruit_icon.set_fruit(_batch_fruit_kind)
	if data.state == State.FERMENTING:
		_start_fermenting(data.left)
	elif data.state == State.READY:
		state = State.READY
		visual.modulate = Color(1.0, 0.85, 0.4)
		ready_to_empty.emit()

func _start_fermenting(remaining := -1.0) -> void:
	state = State.FERMENTING
	became_full.emit()
	_pulse_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_pulse_tween.tween_property(visual, "scale", _visual_rest_scale * pulse_scale, pulse_speed)
	_pulse_tween.tween_property(visual, "scale", _visual_rest_scale, pulse_speed)
	_rock_lid()
	_timer = get_tree().create_timer(ferment_time if remaining < 0 else remaining, false)
	await _timer.timeout
	_timer = null
	if state == State.FERMENTING:
		_finish_fermenting()

func _rock_lid() -> void:
	if _lid_tween:
		_lid_tween.kill()
	lid.scale.y = 1.0
	_lid_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_lid_tween.tween_method(_set_lid_tilt, 0.0, -1.0, 0.14)
	_lid_tween.tween_method(_set_lid_tilt, -1.0, 0.0, 0.20)
	_lid_tween.tween_method(_set_lid_tilt, 0.0, 1.0, 0.14)
	_lid_tween.tween_method(_set_lid_tilt, 1.0, 0.0, 0.20)
	_lid_tween.tween_interval(0.09)

func _set_lid_tilt(tilt: float) -> void:
	lid.rotation_degrees = tilt * 8.0
	lid.position.y = _lid_rest_y - absf(tilt) * 19.0

func _finish_fermenting() -> void:
	state = State.READY
	_lid_tween.kill()
	_pulse_tween.kill()
	_set_lid_tilt(0.0)
	visual.scale = _visual_rest_scale
	visual.modulate = Color(1.0, 0.85, 0.4)  # golden glow = "ready to empty"
	ready_to_empty.emit()

func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_empty_into_still()

func _empty_into_still() -> void:
	if state != State.READY:
		return
	if accept_batch.is_valid() and not accept_batch.call(current_amount, _batch_fruit_kind):
		return
	take_ready_batch()

func open_for_pickup() -> StringName:
	if state != State.READY:
		return &""
	# Fold the lid behind the rim as the beak dips.
	_lid_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_lid_tween.tween_property(lid, "position:y", _lid_rest_y - 32.0, 0.18)
	_lid_tween.tween_property(lid, "scale:y", 0.06, 0.18)
	_lid_tween.chain().tween_callback(lid.hide)
	visual.modulate = Color.WHITE
	liquid.self_modulate = FRUIT_COLORS[_batch_fruit_kind]
	liquid.scale = Vector2.ONE
	liquid.show()
	return _batch_fruit_kind

## Both manual clicks and Pip claim the contents here. Only the first succeeds.
func take_ready_batch() -> int:
	if state != State.READY:
		return 0
	var amount := current_amount
	current_amount = 0
	_batch_fruit_kind = &""
	fruit_icon.set_fruit(&"")
	if liquid.visible:
		_lid_tween.kill()
		liquid.hide()
		lid.show()
		_lid_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		_lid_tween.tween_property(lid, "position:y", _lid_rest_y, 0.22)
		_lid_tween.tween_property(lid, "scale:y", 1.0, 0.22)
	state = State.ACCEPTING
	visual.modulate = Color.WHITE
	_update_label()
	emptied.emit(amount)
	return amount
