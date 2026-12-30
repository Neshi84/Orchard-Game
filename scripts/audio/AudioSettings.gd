extends "res://scripts/MenuDialog.gd"

const Interface := preload("res://scripts/audio/InterfaceAudio.gd")
const LABELS := {
	&"Master": "All sounds", &"Ambience": "Orchard", &"Robots": "Robots", &"Machinery": "Machinery", &"UI": "Menus"
}
var feedback: Interface
var sliders := {}
var mute := CheckButton.new()
var _value_labels := {}
var _status := Label.new()
var _save := Timer.new()


func _add_options(panel: Panel, content: VBoxContainer) -> void:
	panel.custom_minimum_size = Vector2(870, 710)
	content.add_theme_constant_override("separation", 18)
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 7)
	content.add_child(grid)
	for bus in Interface.BUSES:
		_row(grid, bus)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 98)
	content.add_child(buttons)
	mute.text = "Mute all"
	mute.custom_minimum_size.x = 205
	mute.toggled.connect(_muted)
	buttons.add_child(mute)
	var reset := Button.new()
	reset.text = "Reset levels"
	reset.custom_minimum_size = Vector2(184, 48)
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 18)
	_status.text = "Changes are saved automatically"
	content.add_child(_status)
	add_child(_save)
	_save.one_shot = true
	_save.wait_time = 0.3
	_save.timeout.connect(_persist)
	visibility_changed.connect(_on_visibility)


func _row(grid: GridContainer, bus: StringName) -> void:
	var caption := Label.new()
	caption.text = LABELS[bus]
	caption.custom_minimum_size.x = 148
	grid.add_child(caption)
	var slider := HSlider.new()
	slider.accessibility_name = caption.text
	slider.custom_minimum_size = Vector2(375, 49)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.add_theme_stylebox_override("slider", _rail(Color("#553220")))
	slider.add_theme_stylebox_override("grabber_area", _rail(Color("#bd6d1c")))
	slider.add_theme_stylebox_override("grabber_area_highlight", _rail(Color("#db8d21")))
	slider.add_theme_stylebox_override("focus", get_theme_stylebox("focus", "Button"))
	slider.add_theme_icon_override("grabber", _knob(Color("#ffc052")))
	slider.add_theme_icon_override("grabber_highlight", _knob(Color("#fff1ae")))
	slider.value_changed.connect(_changed.bind(bus))
	slider.drag_ended.connect(_preview.bind(bus))
	sliders[bus] = slider
	grid.add_child(slider)
	var amount := Label.new()
	amount.custom_minimum_size.x = 74
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_value_labels[bus] = amount
	grid.add_child(amount)


func _rail(color: Color) -> StyleBoxFlat:
	var rail := StyleBoxFlat.new()
	rail.bg_color = color
	rail.content_margin_top = 5
	rail.content_margin_bottom = 5
	rail.set_corner_radius_all(6)
	return rail


func _knob(fill: Color) -> GradientTexture2D:
	var knob := GradientTexture2D.new()
	knob.width = 30
	knob.height = 30
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1.0, 0.5)
	knob.gradient = Gradient.new()
	knob.gradient.offsets = PackedFloat32Array([0.0, 0.61, 0.72, 0.92, 0.99])
	knob.gradient.colors = PackedColorArray(
		[Color("#fff8c9"), fill, Color("#763610"), Color("#512512"), Color.TRANSPARENT]
	)
	return knob


func open() -> void:
	for bus in sliders:
		sliders[bus].set_value_no_signal(feedback.levels[bus])
		_value_labels[bus].text = "%d%%" % feedback.levels[bus]
	mute.set_pressed_no_signal(feedback.muted)
	super.open()


func _changed(value: float, bus: StringName) -> void:
	feedback.set_level(bus, roundi(value))
	_value_labels[bus].text = "%d%%" % feedback.levels[bus]
	_save.start()


func _muted(value: bool) -> void:
	feedback.set_muted(value)
	_save.start()
	feedback.play(&"press")


func _reset() -> void:
	for slider in sliders.values():
		slider.value = 100
	mute.button_pressed = false
	feedback.play(&"press")


func _preview(changed: bool, bus: StringName) -> void:
	if changed:
		feedback.preview(bus)


func _on_visibility() -> void:
	if not visible and not _save.is_stopped():
		_persist()


func _persist() -> void:
	_save.stop()
	_status.text = "Changes are saved automatically" if feedback.save_levels() else "Could not save these settings"


func _exit_tree() -> void:
	if is_instance_valid(feedback) and not _save.is_stopped():
		_persist()
