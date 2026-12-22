extends ColorRect

const Order = preload("res://scripts/OrchardOrder.gd")
const Scroll = preload("res://scripts/OrderScroll.gd")

signal chosen(order: Order)

var cards: Array[Scroll] = []
var _heading := Label.new()
var _hint := Label.new()
var _note := Label.new()

func _ready() -> void:
	theme = preload("res://assets/robot_picker_theme.tres")
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	center.add_child(column)
	column.add_theme_constant_override("separation", 12)
	_caption(column, _heading, 52)
	_caption(column, _hint, 26)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	row.add_theme_constant_override("separation", 28)
	for tier in range(1, 4):
		var card := Scroll.new()
		card.stars = tier
		row.add_child(card)
		card.action.pressed.connect(_choose.bind(card))
		cards.append(card)
	_caption(column, _note, 22)

func _caption(parent: Control, label: Label, font_size: int) -> void:
	label.theme_type_variation = &"PickerTitle"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#fff0c8"))
	label.add_theme_color_override("font_outline_color", Color("#391c0f"))
	label.add_theme_constant_override("outline_size", 7 if font_size > 30 else 5)
	parent.add_child(label)

func present(stock: Dictionary[StringName, int], earned := 0) -> void:
	get_tree().paused = true
	_note.text = "Only the quantities shown will ship. You keep any extras."
	_heading.text = "Choose your next order" if earned else "Choose an order"
	_hint.text = "In stock / requested"
	if earned:
		_hint.text = "Shipped!  +%d gold     •     %s" % [earned, _hint.text]
	var offers := Order.offers()
	for i in cards.size():
		cards[i].display(offers[i], stock)
	show()

func present_special(order: Order, stock: Dictionary[StringName, int], earned: int) -> void:
	get_tree().paused = true
	_heading.text = "A special order has arrived!"
	_hint.text = ("Shipped!  +%d gold     •     " % earned if earned else "") + "Robot workshop"
	_note.text = "Fruit you and your robots collect goes to this order first."
	for card in cards:
		card.hide()
	var rare := cards[0]
	rare.display(order, stock)
	show()
	rare.pivot_offset = rare.size / 2
	var reveal := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reveal.tween_property(rare, "scale", Vector2.ONE, 0.55).from(Vector2.ONE * 0.72)
	reveal.tween_property(rare, "rotation", 0.0, 0.55).from(-0.09)

func _choose(card: Scroll) -> void:
	if not visible:
		return
	hide()
	get_tree().paused = false
	chosen.emit(card.order)
