extends Camera2D

## Horizontal navigation across the orchard at a constant zoom.
@export var pan_speed := 850.0
@export var follow_smoothing := 5.0
var world_left := 0.0
var world_right := 1920.0
var follow_robot := true
var target: Node2D
var _preview: Node2D
var _center_x := 960.0
var _dragging := false

func _ready() -> void:
	position = Vector2(_center_x, 540)
	make_current()

func _process(delta: float) -> void:
	var axis := Input.get_axis("ui_left", "ui_right")
	axis += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	if not is_zero_approx(axis):
		follow_robot = false
		_center_x += clampf(axis, -1, 1) * pan_speed * delta
	elif is_instance_valid(_preview):
		_center_x = lerpf(_center_x, _preview.global_position.x, 1.0 - exp(-follow_smoothing * delta))
	elif follow_robot and is_instance_valid(target) and not _dragging:
		# Leave room for the player to see the orchard ahead.
		var margin := _half_width() * 0.55
		var desired := clampf(_center_x, target.global_position.x - margin, target.global_position.x + margin)
		_center_x = lerpf(_center_x, desired, 1.0 - exp(-follow_smoothing * delta))
	if _dragging or not is_zero_approx(axis):
		end_preview()
	_apply_center()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		if follow_robot:
			follow_robot = false
		else:
			follow_target()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_dragging = event.pressed
		if _dragging:
			follow_robot = false
	elif event is InputEventMouseMotion and _dragging:
		_center_x -= event.relative.x / zoom.x
		_apply_center()

func preview(animal: Node2D) -> void:
	pan_to(animal.global_position.x)
	_preview = animal

func end_preview() -> void:
	_preview = null

func follow_target() -> void:
	end_preview()
	follow_robot = true
	if is_instance_valid(target):
		_center_x = target.global_position.x
		_apply_center()

func pan_to(x: float) -> void:
	end_preview()
	follow_robot = false
	_center_x = x
	_apply_center()
	force_update_scroll()

func _half_width() -> float:
	return get_viewport_rect().size.x / (2.0 * zoom.x)

func _apply_center() -> void:
	var half_width := _half_width()
	var midpoint := (world_left + world_right) * 0.5
	_center_x = clampf(_center_x, minf(world_left + half_width, midpoint), maxf(world_right - half_width, midpoint))
	position = Vector2(_center_x, 540)
