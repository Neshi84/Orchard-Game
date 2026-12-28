extends Node2D

## Run this scene with F6. No Game, workshop, save file or task scheduler.
const RIVET = preload("res://scenes/Rivet.tscn")
const Visual = preload("res://scripts/robots/v2/RobotV2Visual.gd")

@export var slider_theme: Theme
var reference: Node2D
var zoom := 3.25
var facing := 1.0
var clip := &"idle"
var _buttons := {}
var _styles := {}
var _drives := {}
var _play: Button
var _timeline: HSlider
var _time: Label
var _zoom_slider: HSlider
@onready var rig: Visual = $RobotV2Visual
@onready var rows: VBoxContainer = $Controls/Rows


func _ready() -> void:
	# Same detached artwork as the menu. No second AI to claim targets.
	var shell := RIVET.instantiate()
	reference = shell.get_node("Artwork")
	shell.remove_child(reference)
	shell.free()
	# Rivet draws the far arm one layer below the chassis.
	reference.z_index = 1
	add_child(reference)
	reference.configure([], Color.TRANSPARENT)
	reference.mount(null, false)
	_compare(false)
	_controls()
	_select(&"idle")


func _controls() -> void:
	_label(rows, "Robot V2", 42).theme_type_variation = &"PickerTitle"
	_label(rows, "Experimental animation preview", 21)
	_choices("Style", Visual.Shell.OPTIONS, _styles, rig.chassis.select)
	_choices("Drive", Visual.Drive.OPTIONS, _drives, rig.drive.select)
	_section("Motion")
	var row := _row()
	for i in Visual.CLIPS.size():
		var key: StringName = Visual.CLIPS[i]
		if i == 3:
			row = _row()
		var button := _button(row, key.capitalize(), _select.bind(key))
		button.tooltip_text = "Press %d" % (i + 1)
		_buttons[key] = button
	row = _row()
	_timeline = _slider(row, 0, 4, 0.001, 0)
	_timeline.value_changed.connect(_seek)
	_time = _label(row, "", 20)
	_time.custom_minimum_size.x = 134
	row = _row()
	_play = _button(row, "Pause", _toggle)
	_button(row, "Restart", _restart)
	_section("Playback")
	_adjust("Speed", 0.25, 2.0, 1.0, func(value): rig.player.speed_scale = value)
	_zoom_slider = _adjust("Zoom", 0.5, 4.0, zoom, _zoom)
	_section("Modules")
	_switch("Wicker basket", true, func(on): rig.cargo.visible = on)
	_switch("Antenna", true, func(on): rig.antenna.visible = on)
	_section("View")
	_switch("Face left", false, _flip)
	_switch("Compare with Rivet", false, _compare)
	_switch("Plain background", false, func(on): $Orchard.visible = not on)
	_label(rows, "1–5  Motion     Space  Play / pause     R  Restart", 19)


func _label(parent: Control, caption: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _section(caption: String) -> void:
	var title := _label(rows, caption, 26)
	title.theme_type_variation = &"PickerTitle"
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	title.custom_minimum_size.y = 37


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	rows.add_child(row)
	return row


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 46
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _switch(caption: String, on: bool, action: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = caption
	toggle.button_pressed = on
	toggle.toggled.connect(action)
	rows.add_child(toggle)


func _slider(parent: Control, low: float, high: float, step: float, value: float) -> HSlider:
	var slider := HSlider.new()
	slider.theme = slider_theme
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 34
	parent.add_child(slider)
	return slider


func _adjust(caption: String, low: float, high: float, start: float, change: Callable) -> HSlider:
	var row := _row()
	_label(row, caption, 22).custom_minimum_size.x = 78
	var slider := _slider(row, low, high, 0.25, start)
	var label := _label(row, "%.2f×" % start, 21)
	label.custom_minimum_size.x = 72
	slider.value_changed.connect(
		func(value):
			label.text = "%.2f×" % value
			change.call(value)
	)
	return slider


func _choices(caption: String, keys: Array, buttons: Dictionary, change: Callable) -> void:
	var row := _row()
	row.add_theme_constant_override("separation", 7)
	_label(row, caption, 22).custom_minimum_size.x = 65
	for key in keys:
		var button := _button(row, key.capitalize(), change.bind(key))
		button.add_theme_font_size_override("font_size", 19)
		button.pressed.connect(_highlight.bind(buttons, key))
		buttons[key] = button
	_highlight(buttons, keys[0])


func _highlight(buttons: Dictionary, active: StringName) -> void:
	for key in buttons:
		var button: Button = buttons[key]
		button.modulate = Color.WHITE if key == active else Color(0.84, 0.84, 0.84)
		if key == active:
			var selected := button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			selected.bg_color = Color("#246861")
			button.add_theme_stylebox_override("normal", selected)
		else:
			button.remove_theme_stylebox_override("normal")


func _select(next: StringName) -> void:
	clip = next
	_highlight(_buttons, clip)
	_restart()


func _restart() -> void:
	rig.play_clip(clip)
	_timeline.set_value_no_signal(0)
	_timeline.max_value = rig.player.current_animation_length
	_play.text = "Pause"
	_reference_motion()


func _toggle() -> void:
	if rig.player.is_playing():
		rig.player.pause()
		_play.text = "Play"
	else:
		rig.player.play()
		_play.text = "Pause"
	_reference_motion()


func _seek(seconds: float) -> void:
	if rig.player.is_playing():
		_toggle()
	rig.player.seek(seconds, true)


func _process(_delta: float) -> void:
	var t := rig.player.current_animation_position
	_timeline.set_value_no_signal(t)
	_time.text = "%.2f / %.2f s" % [t, _timeline.max_value]


func _zoom(value: float) -> void:
	zoom = value
	_layout()


func _flip(left: bool) -> void:
	facing = -1.0 if left else 1.0
	_layout()


func _compare(enabled: bool) -> void:
	reference.visible = enabled
	if _zoom_slider:
		_zoom_slider.max_value = 2.75 if enabled else 4.0
	_reference_motion()
	_layout()


func _reference_motion() -> void:
	var active := reference.visible and rig.player.is_playing()
	reference.process_mode = PROCESS_MODE_INHERIT if active else PROCESS_MODE_DISABLED


func _layout() -> void:
	# Leave room for the Bee's open wings when comparing a left-facing pose.
	var origin := 950.0 if reference.visible else 672.0
	var offset := 20.0 if reference.visible else 36.0
	var at := Vector2(origin - offset * zoom * facing, 942)
	rig.transform = Transform2D(Vector2.RIGHT * facing * zoom, Vector2.DOWN * zoom, at)
	reference.transform = Transform2D(rig.transform.x, rig.transform.y, Vector2(332, at.y))


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_select(Visual.CLIPS[event.keycode - KEY_1])
		KEY_SPACE:
			_toggle()
		KEY_R:
			_restart()
		_:
			return
	get_viewport().set_input_as_handled()
