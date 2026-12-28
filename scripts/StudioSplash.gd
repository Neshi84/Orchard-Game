extends ColorRect

const MENU := "res://scenes/MainMenu.tscn"
const Transition = preload("res://scripts/SceneTransition.gd")
var _fade: Tween
var _leaving := false
var _loading: Array[String]

func _ready() -> void:
	_loading = Transition.request_textures([
		"winding_river.png", "orchard_path.png", "robot_picker_frame.png", "bottle_notice_board.png",
		"clockwork_wheel.png", "robot_domes.png", "orchard_customers.png", "fruit_label_parchment.png"
	])
	var logo := TextureRect.new()
	logo.texture = preload("res://assets/studio.jpeg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(logo)
	logo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	logo.anchor_top = 0.09
	logo.anchor_bottom = 0.91
	logo.modulate.a = 0
	_fade = create_tween()
	_fade.set_trans(Tween.TRANS_SINE)
	_fade.tween_property(logo, "modulate:a", 1.0, 0.7)
	_fade.tween_interval(2.0)
	_fade.tween_property(logo, "modulate:a", 0.0, 0.6)
	_fade.tween_callback(_menu)

func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_fade.kill()
		_menu()

func _menu() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_packed(Transition.load_scene(MENU, _loading))
