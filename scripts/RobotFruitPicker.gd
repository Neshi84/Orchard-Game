extends PopupPanel

signal fruit_selected(kind: StringName)
var manage: Callable

const FruitLabel := preload("res://scripts/FruitLabel.gd")

func _ready() -> void:
	$Contents/Title.text = title
	$Contents/Done.pressed.connect(hide)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for kind: StringName in FruitLabel.FRUIT_TEXTURES:
		var choice := CheckButton.new()
		choice.name = kind
		choice.text = kind.capitalize()
		choice.icon = FruitLabel.FRUIT_TEXTURES[kind]
		choice.expand_icon = true
		choice.flat = false
		choice.custom_minimum_size.y = 48
		choice.button_group = group
		$Contents/FruitChoices.add_child(choice)
		choice.pressed.connect(_select.bind(choice))

func open_on_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if manage.is_valid():
			manage.call()
		else:
			popup_centered()

func _select(choice: CheckButton) -> void:
	fruit_selected.emit(choice.name if choice.button_pressed else &"")
