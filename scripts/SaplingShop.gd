extends Control

const FruitLabel = preload("res://scripts/FruitLabel.gd")
const TreeScript = preload("res://scripts/Tree.gd")
const SHOP_THEME = preload("res://assets/robot_picker_theme.tres")

var game
var camera: Camera2D
var selected: StringName
var previous_x: float
var was_following: bool
var sunburst := false
var rare_choice: Button
var choices := {}
var balance := Label.new()
var dialog := PanelContainer.new()
var toolbar := HBoxContainer.new()
var hint := Label.new()
var preview := Node2D.new()
var canopy := Sprite2D.new()
var footprint := Line2D.new()
var shade := ColorRect.new()
var selling := false
var sale_target: Node2D
var shop_menu := VBoxContainer.new()
var confirmation := VBoxContainer.new()
var sale_title := Label.new()
var warning_label := Label.new()
var sell_button: Button
var confirm_button: Button

func setup(world: Node2D, controls: VBoxContainer, world_camera: Camera2D) -> void:
	game = world
	camera = world_camera
	name = "SaplingShop"
	process_mode = PROCESS_MODE_ALWAYS
	theme = SHOP_THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var shop := _button("Sapling shop", open)
	shop.theme = SHOP_THEME
	shop.icon = TreeScript.SAPLING
	shop.add_theme_constant_override("icon_max_width", 41)
	shop.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	shop.custom_minimum_size = Vector2(228, 54)
	controls.add_child(shop)

	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.06, 0.035, 0.01, 0.52)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialog)
	dialog.add_theme_stylebox_override("panel", theme.get_stylebox("panel", "PopupPanel"))
	dialog.custom_minimum_size = Vector2(640, 400)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := shop_menu
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	dialog.add_child(column)
	var title := Label.new()
	title.text = "Sapling shop"
	title.theme_type_variation = &"PickerTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(balance)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	for kind in game.varieties:
		var card := VBoxContainer.new()
		row.add_child(card)
		var fruit := TextureRect.new()
		fruit.texture = FruitLabel.FRUIT_TEXTURES[kind]
		fruit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fruit.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fruit.custom_minimum_size = Vector2(150, 74)
		card.add_child(fruit)
		var choice := _button(String(kind).capitalize(), _choose.bind(kind))
		choices[kind] = choice
		card.add_child(choice)
	rare_choice = _button("", _choose.bind(&"apple", true))
	rare_choice.icon = TreeScript.SAPLING
	rare_choice.add_theme_constant_override("icon_max_width", 38)
	rare_choice.tooltip_text = "Golden foliage and 50% faster apple production"
	column.add_child(rare_choice)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	column.add_child(actions)
	sell_button = _button("Sell a tree", _start_sale)
	actions.add_child(sell_button)
	actions.add_child(_button("Cancel", cancel))

	dialog.add_child(confirmation)
	confirmation.alignment = BoxContainer.ALIGNMENT_CENTER
	confirmation.add_theme_constant_override("separation", 24)
	sale_title.theme_type_variation = &"PickerTitle"
	sale_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirmation.add_child(sale_title)
	warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirmation.add_child(warning_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	confirmation.add_child(buttons)
	buttons.add_child(_button("Keep tree", _back_to_selection))
	confirm_button = _button("", _confirm_sale)
	confirm_button.custom_minimum_size.x = 202
	buttons.add_child(confirm_button)
	confirmation.hide()

	add_child(toolbar)
	toolbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toolbar.position.y = 58
	toolbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toolbar.add_theme_constant_override("separation", 18)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("outline_size", 7)
	hint.add_theme_color_override("font_outline_color", Color("#301d13"))
	toolbar.add_child(hint)
	toolbar.add_child(_button("Cancel", cancel))

	game.add_child(preview)
	preview.hide()
	preview.z_index = 7
	preview.add_child(canopy)
	var shoot := Sprite2D.new()
	shoot.texture = TreeScript.SAPLING
	shoot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shoot.scale = Vector2.ONE * 0.08
	shoot.offset.y = -shoot.texture.get_height() * 0.44
	preview.add_child(shoot)
	var radius: float = game.TREE_SPACING * 0.5
	footprint.points = PackedVector2Array([Vector2(-radius, -12), Vector2(-radius, 0), Vector2(radius, 0), Vector2(radius, -12)])
	footprint.width = 6
	preview.add_child(footprint)

func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.expand_icon = true
	button.custom_minimum_size = Vector2(144, 46)
	button.pressed.connect(action)
	return button

func open() -> void:
	if get_tree().paused or visible:
		return
	get_tree().paused = true
	confirmation.hide()
	shop_menu.show()
	sell_button.disabled = game.trees.size() == game.varieties.size()
	sell_button.tooltip_text = "Only trees you plant can be sold" if sell_button.disabled else "Sell a planted tree for %d gold" % game.tree_sale_price
	rare_choice.visible = game.rare_saplings > 0
	rare_choice.text = "Sunburst apple  ×%d   •   Free to plant" % game.rare_saplings
	balance.text = "%d gold each     •     You have %d gold" % [game.sapling_cost, game.gold]
	for choice in choices.values():
		choice.disabled = game.gold < game.sapling_cost
		if choice.disabled:
			choice.add_theme_stylebox_override("disabled", theme.get_stylebox("normal", "Button"))
			choice.add_theme_color_override("font_disabled_color", Color("#bfaa93"))
	dialog.show()
	shade.show()
	toolbar.hide()
	show()

func _survey() -> void:
	# Keep harvest timers frozen while the player surveys planting sites.
	camera.process_mode = PROCESS_MODE_ALWAYS
	previous_x = camera.position.x
	was_following = camera.follow_robot
	camera.follow_robot = false
	dialog.hide()
	shade.hide()
	toolbar.show()

func _start_sale() -> void:
	_survey()
	selling = true
	var nearest: Node2D
	for tree in game.trees:
		if tree in game.varieties.values():
			continue
		if not nearest or absf(tree.position.x - previous_x) < absf(nearest.position.x - previous_x):
			nearest = tree
	if nearest and absf(nearest.position.x - previous_x) > get_viewport_rect().size.x * 0.4:
		camera.pan_to(nearest.position.x)

func _tree_at(point: Vector2) -> Node2D:
	for tree in game.trees:
		var top := 810.0 if tree.sapling_kind != &"" else 570.0
		var radius := 65.0 if tree.sapling_kind != &"" else 126.0
		if absf(point.x - tree.position.x) <= radius and point.y >= top and point.y <= 980:
			return tree
	return null

func _draw() -> void:
	if not selling or sale_target:
		return
	var hover := _tree_at(game.get_local_mouse_position())
	for tree in game.trees:
		if not game.tree_sale_error(tree).is_empty():
			continue
		var center: Vector2 = tree.get_global_transform_with_canvas().origin
		var young: bool = tree.sapling_kind != &""
		center.y += 110 if young else -12
		var tint := Color("#ffec7a") if tree == hover else Color("#f9fff0")
		for width in [8, 4]:
			draw_arc(center, 76 if young else 162, 0, TAU, 88, Color("#633315") if width == 8 else tint, width, true)

func _ask_sale(tree: Node2D) -> void:
	if not game.tree_sale_error(tree).is_empty():
		game.feedback.play(&"blocked")
		return
	sale_target = tree
	camera.process_mode = PROCESS_MODE_INHERIT
	var kind := String(tree.get_meta("variety"))
	if tree.sunburst:
		kind = "Sunburst apple"
	sale_title.text = "Sell this %s %s?" % [kind, "sapling" if tree.sapling_kind != &"" else "tree"]
	warning_label.text = "This clears the planting spot."
	if not tree.active_fruits.is_empty():
		warning_label.text += "\nYou'll lose any uncollected fruit."
	if tree.fertilizer_left > 0:
		warning_label.text += "\nThe fertilizer boost will be lost."
	confirm_button.text = "Sell for %d gold" % game.tree_sale_price
	shop_menu.hide()
	confirmation.show()
	toolbar.hide()
	shade.show()
	dialog.show()
	queue_redraw()

func _back_to_selection() -> void:
	sale_target = null
	camera.process_mode = PROCESS_MODE_ALWAYS
	dialog.hide()
	shade.hide()
	toolbar.show()

func _confirm_sale() -> void:
	if sale_target and game.sell_tree(sale_target):
		_finish()

func _choose(kind: StringName, rare := false) -> void:
	_survey()
	sunburst = rare
	selected = kind
	if absf(previous_x - game.WORLD_TILE_WIDTH * 0.5) < 260.0:
		camera.pan_to(-game.WORLD_TILE_WIDTH * 0.5)
	var template = game.varieties[kind]
	var sprite: Sprite2D = template.get_node("Sprite2D")
	canopy.texture = sprite.texture
	canopy.scale = sprite.global_scale
	canopy.position = Vector2(0, sprite.global_position.y - TreeScript.GROUND_Y)
	preview.show()
	_update_preview()

func _process(_delta: float) -> void:
	if selling and not sale_target:
		var tree := _tree_at(game.get_local_mouse_position())
		var message: String = game.tree_sale_error(tree)
		hint.add_theme_color_override("font_color", Color("#fff1af"))
		hint.text = (message if message else "Click to sell for %d gold" % game.tree_sale_price) + "\nA / D or middle drag to pan"
		queue_redraw()
	elif selected != &"":
		_update_preview()

func _update_preview() -> void:
	var mouse: Vector2 = game.get_local_mouse_position()
	preview.position = Vector2(mouse.x, TreeScript.GROUND_Y)
	var warning: String = game.planting_error(preview.position.x, sunburst)
	if mouse.y < 475:
		warning = "Move down toward the grass"
	var valid := warning.is_empty()
	footprint.default_color = Color("#9bff65") if valid else Color("#ff483f")
	canopy.modulate = Color(1, 1, 1, 0.45) if valid else Color(1, 0.25, 0.17, 0.6)
	hint.add_theme_color_override("font_color", Color("#edffd1") if valid else Color("#ffb499"))
	var action := "Click to plant %s for %d gold" % [String(selected), game.sapling_cost]
	if sunburst:
		action = "Click to plant a free Sunburst apple tree"
		if valid:
			canopy.modulate = Color(1.65, 0.93, 0.43, 0.6)
	hint.text = (action if valid else warning) + "\nA / D or middle drag to pan"

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if selling:
			if not sale_target:
				_ask_sale(_tree_at(game.get_global_transform_with_canvas().affine_inverse() * event.position))
		elif selected == &"":
			cancel()
		else:
			var point: Vector2 = game.get_global_transform_with_canvas().affine_inverse() * event.position
			if point.y >= 475 and game.plant_tree(selected, point.x, sunburst):
				_finish()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		cancel()

func cancel() -> void:
	if selling or selected != &"":
		camera.pan_to(previous_x)
		camera.follow_robot = was_following
	_finish()

func _finish() -> void:
	camera.process_mode = PROCESS_MODE_INHERIT
	get_tree().paused = false
	selected = &""
	selling = false
	sale_target = null
	queue_redraw()
	preview.hide()
	hide()
