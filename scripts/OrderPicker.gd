extends ColorRect

const Order = preload("res://scripts/OrchardOrder.gd")
const Scroll = preload("res://scripts/OrderScroll.gd")

signal chosen(order: Order)

var cards: Array[Scroll] = []
var _heading := Label.new()
var _hint := Label.new()
var _note := Label.new()
var _arrival := HBoxContainer.new()
var _thanks := Label.new()
var _customer := TextureRect.new()
var _cart := TextureRect.new()
var _arrival_motion: Tween

func _ready() -> void:
	theme = preload("res://assets/robot_picker_theme.tres")
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	center.add_child(column)
	column.add_theme_constant_override("separation", 12)
	_arrival.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_arrival)
	for icon in [_customer, _cart]:
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(86, 86)
		icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_arrival.add_child(icon)
	_cart.texture = Order.portrait(5)
	_caption(_arrival, _thanks, 23)
	_caption(column, _heading, 46)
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

func present(
	stock: Dictionary[StringName, int], icons: Dictionary, offers: Array, shipped: Order, progress: String
) -> void:
	get_tree().paused = true
	_note.text = progress
	_heading.text = "Choose your next order" if shipped else "Choose an order"
	_hint.text = "In stock / requested    •    You keep everything left over"
	_arrival.visible = shipped != null
	if shipped:
		_customer.texture = Order.portrait(shipped.customer)
		var extra := ""
		if shipped.customer == Order.Customer.BOTANIST:
			extra = "  + Sunburst apple sapling"
		if shipped.customer == Order.Customer.FESTIVAL:
			extra = "  +1 festival star"
		_thanks.text = "   “%s”    +%d gold%s" % [Order.PEOPLE[shipped.customer][2], shipped.reward, extra]
		if _arrival_motion:
			_arrival_motion.kill()
		_arrival_motion = create_tween().set_parallel()
		_arrival_motion.tween_property(_arrival, "modulate:a", 1.0, 0.3).from(0.0)
		_arrival_motion.tween_method(_roll_in, 0.0, 1.0, 0.85)
	for i in cards.size():
		cards[i].display(offers[i], stock, icons)
	show()

func _roll_in(t: float) -> void:
	var travel := pow(1.0 - t, 3.0)
	var hop := sin(t * TAU * 3) * (1.0 - t)
	_customer.position = Vector2(-230 * travel, -absf(hop) * 9)
	_customer.rotation = 0.12 * hop
	_cart.position = Vector2(86 - 230 * travel, -absf(hop) * 3)
	_cart.rotation = 0.045 * hop

func _choose(card: Scroll) -> void:
	if not visible:
		return
	hide()
	get_tree().paused = false
	chosen.emit(card.order)
