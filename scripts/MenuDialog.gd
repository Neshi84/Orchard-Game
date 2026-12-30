extends ColorRect

signal back
signal confirmed
@export var heading := ""
@export var message := ""
@export var back_text := ""
@export var confirm_text := ""
var cancel: Button

func _ready() -> void:
	color = Color(0.05,0.025,0.015,0.62)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(780,396)
	panel.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "PopupPanel"))
	panel.material = ShaderMaterial.new()
	panel.material.shader = preload("res://assets/workshop_frame.gdshader")
	center.add_child(panel)
	var content := VBoxContainer.new()
	panel.add_child(content)
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 30)
	for caption in [heading, message]:
		if caption.is_empty():
			continue
		var label := Label.new()
		label.text = caption
		label.theme_type_variation = &"PickerTitle"
		label.add_theme_font_size_override("font_size", 43 if caption == heading else 25)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(label)
	_add_options(panel, content)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	content.add_child(row)
	cancel = preload("res://scripts/MenuButton.gd").new(back_text)
	row.add_child(cancel)
	cancel.pressed.connect(back.emit)
	if not confirm_text.is_empty():
		var accept := preload("res://scripts/MenuButton.gd").new(confirm_text)
		row.add_child(accept)
		accept.pressed.connect(confirmed.emit)

func _add_options(_panel: Panel, _content: VBoxContainer) -> void:
	pass

func open() -> void:
	show()
	cancel.grab_focus()
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18).from(0.0)
