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
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	dialog.add_child(column)
	var title := Label.new()
	title.text = "Choose a sapling"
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
	var close := _button("Cancel", cancel)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)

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

func _choose(kind: StringName, rare := false) -> void:
	# Keep harvest timers frozen while the player surveys planting sites.
	camera.process_mode = PROCESS_MODE_ALWAYS
	sunburst = rare
	selected = kind
	previous_x = camera.position.x
	was_following = camera.follow_robot
	camera.follow_robot = false
	if absf(previous_x - game.WORLD_TILE_WIDTH * 0.5) < 260.0:
		camera.pan_to(-game.WORLD_TILE_WIDTH * 0.5)
	var template = game.varieties[kind]
	var sprite: Sprite2D = template.get_node("Sprite2D")
	canopy.texture = sprite.texture
	canopy.scale = sprite.global_scale
	canopy.position = Vector2(0, sprite.global_position.y - TreeScript.GROUND_Y)
	dialog.hide()
	shade.hide()
	toolbar.show()
	preview.show()
	_update_preview()

func _process(_delta: float) -> void:
	if selected != &"":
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
		if selected == &"":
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
	if selected != &"":
		camera.pan_to(previous_x)
		camera.follow_robot = was_following
	_finish()

func _finish() -> void:
	camera.process_mode = PROCESS_MODE_INHERIT
	get_tree().paused = false
	selected = &""
	preview.hide()
	hide()
