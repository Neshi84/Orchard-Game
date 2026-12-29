extends NinePatchRect

## The same parchment serves as an offer card and the active HUD tracker.
const Order = preload("res://scripts/OrchardOrder.gd")
const PAPER = preload("res://assets/order_scroll.svg")
const COIN = preload("res://assets/gold_coin.svg")
const FRUIT = preload("res://scripts/FruitLabel.gd").FRUIT_TEXTURES
const INK := Color("#411e0c")
const GREEN := Color("#31652c")
const OPEN_HEIGHT := 411.0
const CLOSED_HEIGHT := 75.0

# Offers use one to three stars. Zero denotes the active, rollable order.
var stars := 0
var order: Order
var action := Button.new()
var rolled := false
var workshop_request := false
var option: Button
var _portrait: TextureRect
var _name: Label
var _quote: Label
var _work: Label
var _roll: Tween
var _paper := Control.new()
var _title := Label.new()
var _price := Label.new()
var _prize_icon: TextureRect
var _shine := 0.0
var _summary: Label
var _detail: Label
var _compact: Label
var _rows := VBoxContainer.new()
var _counts: Dictionary[StringName, Label] = {}

func _ready() -> void:
	theme = preload("res://assets/robot_picker_theme.tres")
	var offer := stars > 0
	patch_margin_top = 39
	patch_margin_bottom = 36
	if offer:
		texture = PAPER
		patch_margin_left = 38
		patch_margin_right = 38
		custom_minimum_size = Vector2(404, 648)
		size = custom_minimum_size
	else:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_compact = Label.new()
		_label(self, _compact, 0, 39, 17)
		_compact.hide()

	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.clip_contents = true
	add_child(_paper)
	_paper.size = size - Vector2(0, patch_margin_bottom)
	_portrait = _icon(_paper, COIN, 108 if offer else 48)
	_portrait.size = _portrait.custom_minimum_size
	_portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_portrait.position = Vector2(148, 78) if offer else Vector2(34, 43)
	_label(_paper, _title, 216 if offer else 47, 36, 25 if offer else 20)
	if not offer:
		option = CheckButton.new() if workshop_request else Button.new()
		_work = Label.new()
		_title.position.x = 82
		_title.size.x = 170
		_label(_paper, _work, 249, 24, 15)
		_paper.add_child(option)
		option.size = Vector2(208, 42) if workshop_request else Vector2(160, 37)
		option.position = Vector2((size.x - option.size.x) / 2, 277)
		option.add_theme_font_size_override("font_size", 17)
		option.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if offer:
		_summary = Label.new()
		_name = Label.new()
		_quote = Label.new()
		_detail = Label.new()
		_label(_paper, _name, 179, 38, 28)
		_label(_paper, _quote, 251, 30, 18)
		_label(_paper, _summary, 285, 30, 19)
		_label(_paper, _detail, 500, 32, 18)

	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.alignment = BoxContainer.ALIGNMENT_CENTER
	_rows.add_theme_constant_override("separation", 5)
	_paper.add_child(_rows)
	_rows.position = Vector2(80, 316) if offer else Vector2(54, 97)
	_rows.size = Vector2(244, 136) if offer else Vector2(192, 115)

	var payout := HBoxContainer.new()
	payout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	payout.alignment = BoxContainer.ALIGNMENT_CENTER
	payout.add_theme_constant_override("separation", 8)
	_paper.add_child(payout)
	payout.position.y = 453 if offer else 213
	payout.size = Vector2(size.x, 44 if offer else 36)
	_prize_icon = _icon(payout, COIN, 36 if offer else 26)
	_label(payout, _price, 0, 0, 32 if offer else 24)
	_price.add_theme_color_override("font_color", Color("#713909"))

	_paper.add_child(action)
	action.size = Vector2(216, 52) if offer else Vector2(160, 41)
	action.position = Vector2((size.x - action.size.x) / 2, 545 if offer else 323)
	action.text = "Accept" if offer else "Ship order"
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var disabled := theme.get_stylebox("normal", "Button").duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#ca9e69")
	disabled.border_color = Color("#ba8953")
	action.add_theme_stylebox_override("disabled", disabled)
	action.add_theme_color_override("font_disabled_color", Color("#65401f"))

func _label(parent: Control, label: Label, y: float, height: float, font_size: int) -> void:
	label.theme_type_variation = &"PickerTitle"
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	if height > 0:
		label.position = Vector2(0, y)
		label.size = Vector2(size.x, height)

func _icon(parent: Control, asset: Texture2D, width: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = asset
	icon.custom_minimum_size = Vector2(width, width)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

func display(value: Order, stock: Dictionary[StringName, int]) -> void:
	order = value
	_title.text = order.title
	_portrait.texture = Order.portrait(order.customer)
	if stars:
		_name.text = Order.PEOPLE[order.customer][0]
		_quote.text = "“%s”" % Order.PEOPLE[order.customer][1]
	else:
		option.text = "Collect fruit" if order.special else "Open hopper"
		option.tooltip_text = "Share fruit with the workshop" if order.special else "Set fruit priority at the hopper"
	action.tooltip_text = order.perk()
	_price.text = "1 reward" if order.special else "%d gold" % order.reward
	_prize_icon.texture = preload("res://scripts/assembly/PartArt.gd").gear() if order.special else COIN
	set_process(order.special)
	queue_redraw()
	if stars:
		_summary.text = "%d fruit" % order.quantity if order.special else "%d bottles" % order.quantity
		_detail.text = order.perk()
	_counts.clear()
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for kind in order.needs:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 9)
		_rows.add_child(row)
		_icon(row, FRUIT[kind], 40 if stars else 32)
		var fruit := Label.new()
		_label(row, fruit, 0, 0, 24 if stars else 20)
		fruit.text = String(kind).capitalize()
		var count := Label.new()
		_label(row, count, 0, 0, 24 if stars else 20)
		count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_counts[kind] = count
	update_stock(stock)
	show()
	if not stars:
		_set_height(CLOSED_HEIGHT)
		_animate_roll(false)

func update_stock(stock: Dictionary[StringName, int]) -> void:
	for kind in order.needs:
		var have := stock[kind] if stars else mini(stock[kind], order.needs[kind])
		var label := _counts[kind]
		label.text = "%s / %d" % [str(have) if have < 1000 else "999+", order.needs[kind]]
		label.add_theme_color_override("font_color", GREEN if have >= order.needs[kind] else INK)
	if stars:
		action.text = "Accept" if order.packed(stock) < order.quantity else "Accept · Ready"
		return
	var packed := order.packed(stock)
	action.disabled = packed < order.quantity
	action.text = "Claim reward" if order.special else "Ship order"
	var ready_text := "Reward ready!" if order.special else "Ready to ship!"
	_compact.text = "%s   %d/%d" % [order.title, packed, order.quantity] if action.disabled else ready_text
	_compact.add_theme_color_override("font_color", INK if action.disabled else GREEN)

func show_progress(text: String) -> void:
	_work.text = text

func _gui_input(event: InputEvent) -> void:
	if stars == 0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_animate_roll(not rolled)

func _animate_roll(close: bool) -> void:
	if _roll:
		_roll.kill()
	rolled = close
	tooltip_text = "Unroll order" if rolled else "Roll up order"
	_compact.hide()
	action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	option.mouse_filter = Control.MOUSE_FILTER_IGNORE
	option.focus_mode = Control.FOCUS_NONE
	action.focus_mode = Control.FOCUS_NONE
	_roll = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_roll.tween_method(_set_height, size.y, CLOSED_HEIGHT if close else OPEN_HEIGHT, 0.32)
	_roll.tween_callback(_finish_roll)

func _set_height(height: float) -> void:
	size.y = height
	# Clip the writing at the moving bottom roller, keeping its size unchanged.
	_paper.size.y = height - patch_margin_bottom
	queue_redraw()

func _finish_roll() -> void:
	_compact.visible = rolled
	if not rolled:
		option.mouse_filter = Control.MOUSE_FILTER_STOP
		action.mouse_filter = Control.MOUSE_FILTER_STOP
		option.focus_mode = Control.FOCUS_ALL
		action.focus_mode = Control.FOCUS_ALL
	queue_redraw()

func _draw() -> void:
	if stars:
		if order and order.special:
			_gild()
			for i in 5:
				_star(Vector2(size.x / 2 + (i - 2) * 33, 58))
		else:
			for i in stars:
				_star(Vector2(size.x / 2 + (i - (stars - 1) / 2.0) * 33, 58))
		return

	# Reveal the original paper above a sliding roller. Stretching the
	# texture would move the printed divider through the title mid-roll.
	var bottom := size.y - patch_margin_bottom
	var sheet := PAPER.get_size()
	var cut := sheet.y - patch_margin_bottom
	var fraction := bottom / (OPEN_HEIGHT - patch_margin_bottom)
	draw_texture_rect_region(PAPER, Rect2(0, 0, size.x, bottom),
		Rect2(0, 0, sheet.x, cut * fraction))
	draw_texture_rect_region(PAPER, Rect2(0, bottom, size.x, patch_margin_bottom),
		Rect2(0, cut, sheet.x, patch_margin_bottom))
	if order and order.special:
		_gild()
	if bottom > 98:
		draw_line(Vector2(49, 93), Vector2(251, 93), Color("#b7824d"), 1.5, true)
	var y := 20.0 if rolled else 66.0
	var tip := 4.0 if rolled else -4.0
	var x := size.x - 46.0
	draw_polyline(PackedVector2Array([
		Vector2(x - 7, y - tip), Vector2(x, y + tip), Vector2(x + 7, y - tip)
	]), INK, 3, true)

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_shine = fmod(_shine + delta * 0.48, 1.0)
		queue_redraw()

func _gild() -> void:
	var frame := Rect2(23, 33, size.x - 46, size.y - 66)
	draw_rect(frame, Color(1, 0.66, 0.04, 0.22 + 0.09 * sin(TAU * _shine)), false, 22, true)
	draw_rect(frame, Color("#93511b"), false, 8, true)
	draw_rect(frame, Color("#ffcf42"), false, 5, true)
	draw_rect(frame.grow(-2), Color("#fff8bd"), false, 1.5, true)
	for side in [0, 1]:
		var x := frame.position.x if side == 0 else frame.end.x
		for y in [frame.position.y, frame.end.y]:
			draw_circle(Vector2(x,y), 8, Color("#894414"), true, -1, true)
			draw_circle(Vector2(x,y), 6, Color("#ffc33a"), true, -1, true)
			draw_circle(Vector2(x-1,y-2), 3, Color("#fff7bf"), true, -1, true)
		var point := Vector2(x, frame.position.y + frame.size.y * absf(_shine - side))
		var ray := 13.0 * sin(PI * _shine)
		for axis in [Vector2.UP, Vector2.RIGHT]:
			draw_line(point - axis * ray, point + axis * ray, Color.WHITE, 2.4, true)

func _star(center: Vector2) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(center + Vector2.UP.rotated(PI * i / 5) * (13 if i % 2 == 0 else 6.5))
	draw_colored_polygon(points, Color("#f7af22"))
	points.append(points[0])
	draw_polyline(points, Color("#904912"), 2, true)
