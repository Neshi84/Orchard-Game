extends Control

const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")
const Choice = preload("res://scripts/MenuButton.gd")
const Fade = preload("res://scenes/SceneTransition.tscn")
const Transition = preload("res://scripts/SceneTransition.gd")
const GAME := "res://scenes/Game.tscn"
var save_path := Progress.SAVE_PATH
var feedback := preload("res://scripts/audio/InterfaceAudio.gd").new()
var resume := Choice.new("Continue")
var fresh := Choice.new("New Game")
var settings := Choice.new("Settings")
var options := preload("res://scenes/SettingsMenu.tscn").instantiate()
var confirm := preload("res://scenes/ConfirmationDialog.tscn").instantiate()
var _choices := VBoxContainer.new()
var _return_to: Button
var _leaving := false

func _ready() -> void:
	if save_path != Progress.SAVE_PATH:
		feedback.path = ""
	add_child(feedback)
	options.feedback = feedback
	theme = preload("res://assets/robot_picker_theme.tres")
	add_child(preload("res://scenes/MenuBackground.tscn").instantiate())
	var board := TextureRect.new()
	board.texture = preload("res://assets/bottle_notice_board.png")
	board.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	board.position = Vector2(32,282)
	board.size = Vector2(762,687)
	add_child(board)
	var title := Label.new()
	title.text = ProjectSettings.get_setting("application/config/name", "Orchard Game")
	title.theme_type_variation = &"PickerTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 87)
	title.add_theme_color_override("font_color", Color("#ffdf83"))
	title.add_theme_color_override("font_outline_color", Color("#492010"))
	title.add_theme_constant_override("outline_size", 19)
	title.add_theme_color_override("font_shadow_color", Color("#8d4017"))
	title.add_theme_constant_override("shadow_offset_y", 7)
	title.add_theme_constant_override("shadow_outline_size", 15)
	title.position = Vector2(18,168)
	title.size.x = 790
	add_child(title)
	_choices.position = Vector2(192,497)
	_choices.size = Vector2(442,329)
	_choices.alignment = BoxContainer.ALIGNMENT_CENTER
	_choices.add_theme_constant_override("separation", 23)
	add_child(_choices)
	for button in [resume, fresh, settings]:
		button.custom_minimum_size.y = 86
		button.add_theme_font_size_override("font_size", 37)
		_choices.add_child(button)
	resume.disabled = not Progress.can_continue(save_path)
	resume.pressed.connect(_start.bind(false))
	fresh.pressed.connect(_new_game)
	settings.pressed.connect(_show_dialog.bind(options,settings))
	for dialog in [options, confirm]:
		add_child(dialog)
		dialog.hide()
		feedback.watch(dialog)
		dialog.back.connect(_back)
	confirm.confirmed.connect(_start.bind(true))
	(fresh if resume.disabled else resume).grab_focus()
	add_child(Fade.instantiate())

func _show_dialog(dialog, source: Button) -> void:
	if _leaving:
		return
	_return_to = source
	for button in _choices.get_children():
		button.focus_mode = FOCUS_NONE
	dialog.open()

func _back() -> void:
	if _leaving:
		return
	options.hide()
	confirm.hide()
	for button in _choices.get_children():
		button.focus_mode = FOCUS_ALL
	_return_to.grab_focus()

func _input(event: InputEvent) -> void:
	if _leaving:
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and (options.visible or confirm.visible):
		get_viewport().set_input_as_handled()
		_back()

func _new_game() -> void:
	if FileAccess.file_exists(save_path):
		_show_dialog(confirm, fresh)
	else:
		_start(true)

func _start(new_game: bool) -> void:
	if _leaving:
		return
	if not new_game and not Progress.can_continue(save_path):
		feedback.play(&"blocked")
		resume.disabled = true
		fresh.grab_focus()
		return
	_leaving = true
	feedback.play(&"press")
	# Only load the orchard once the player commits to entering it.
	var loading := Transition.request_textures([
		"squirrel_run.png", "fox_rig.png", "fox_den.png", "hedgehog.png", "hedgehog_stump.png",
		"pip.png", "bottling_station.png", "bench_conveyor.png", "pig.png"
	])
	var shade := ColorRect.new()
	shade.color = Color("#0d1928")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	await create_tween().tween_property(shade, "modulate:a", 1.0, 0.32).from(0.0).finished
	var scene := Transition.load_scene(GAME, loading)
	if not scene:
		shade.queue_free()
		_leaving = false
		if confirm.visible:
			_back()
		return
	var game = scene.instantiate()
	game.workshop.path = save_path
	game.fresh_start = new_game
	game.add_child(Fade.instantiate())
	get_tree().change_scene_to_node(game)
