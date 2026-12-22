extends ColorRect

@onready var resume_button: Button = $Board/Buttons/Resume
@onready var quit_button: Button = $Board/Buttons/Quit
var _was_paused := false
var save_game: Callable

func _ready() -> void:
	resume_button.pressed.connect(_set_open.bind(false))
	quit_button.text = "Save & quit"
	quit_button.pressed.connect(_quit)

func _quit() -> void:
	if not save_game.is_valid() or save_game.call():
		get_tree().quit()
	else:
		$Board/Title.text = "Save failed"

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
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
