extends ColorRect

@onready var resume_button: Button = $Board/Buttons/Resume
@onready var quit_button: Button = $Board/Buttons/Quit
var _was_paused := false
var save_game: Callable
var feedback
var options
var sound_button: Button
var _quitting := false

func _ready() -> void:
	resume_button.pressed.connect(_set_open.bind(false))
	quit_button.text = "Save & quit"
	quit_button.pressed.connect(_quit)
	sound_button = resume_button.duplicate(0)
	sound_button.text = "Sound"
	sound_button.name = "Sound"
	$Board/Buttons.add_child(sound_button)
	$Board/Buttons.move_child(sound_button, 1)
	sound_button.pressed.connect(_sound)

func _sound() -> void:
	if not options:
		options = preload("res://scenes/SettingsMenu.tscn").instantiate()
		options.theme = preload("res://assets/robot_picker_theme.tres")
		options.feedback = feedback
		add_child(options)
		options.back.connect(_close_options)
	$Board.hide()
	options.open()
	feedback.play(&"open")

func _close_options() -> void:
	options.hide()
	$Board.show()
	sound_button.grab_focus()
	feedback.play(&"close")

func _quit() -> void:
	if _quitting:
		return
	if not save_game.is_valid() or save_game.call():
		_quitting = true
		feedback.play(&"save")
		for button in $Board/Buttons.get_children():
			button.disabled = true
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()
	else:
		feedback.play(&"blocked")
		$Board/Title.text = "Save failed"

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _quitting:
			return
		if options and options.visible:
			_close_options()
		else:
			_set_open(not visible)

func _set_open(open: bool) -> void:
	if open:
		_was_paused = get_tree().paused
	get_tree().paused = open or _was_paused
	visible = open
	if open:
		resume_button.grab_focus()
		if save_game.is_valid() and not save_game.call():
			$Board/Title.text = "Save failed"
