extends ColorRect

signal closed

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")
const Art = preload("res://scripts/assembly/PartArt.gd")
const Slot = preload("res://scripts/assembly/PartSlot.gd")
const Blueprint = preload("res://scripts/assembly/Blueprint.gd")

var state: Progress
var blueprint := Blueprint.new()
var cells: Array[Slot] = []
var tabs := {}
var assemble_button: Button
var launcher: Button
var _workshop: Panel
var _reward: Panel
var _reward_art := Art.new()
var _reward_title: Label
var _total: Label
var _progress: Label
var _instruction: Label
var _built: Label
var _done: Button
var _busy := false
var _model := "kettle"

func setup(progress: Progress, controls: VBoxContainer) -> void:
	name = "AssemblyBench"
	state = progress
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = preload("res://assets/robot_picker_theme.tres")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.05,0.025,0.015,0.66)
	hide()
	launcher = _button(controls, "Robot bench", open, Vector2.ZERO, Vector2(234,52))
	launcher.theme = theme
	launcher.icon = Art.gear()
	launcher.expand_icon = true
	launcher.add_theme_constant_override("icon_max_width", 37)
	launcher.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	launcher.focus_mode = Control.FOCUS_NONE
	_make_bench()
	_make_reward()
	state.inventory.changed.connect(_refresh)
	_refresh()

func _panel(dim: Vector2) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", theme.get_stylebox("panel", "PopupPanel"))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.size = dim
	panel.position -= dim / 2
	panel.pivot_offset = dim / 2
	panel.hide()
	return panel

func _label(parent: Control, caption: String, pos: Vector2, width: int, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = &"PickerTitle"
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = pos
	label.size.x = width
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, callback: Callable, pos: Vector2, dim: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = dim
	button.position = pos
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	button.add_theme_stylebox_override("disabled", theme.get_stylebox("normal","Button"))
	button.add_theme_color_override("font_disabled_color", Color("#dcc099"))
	parent.add_child(button)
	return button

func _make_bench() -> void:
	_workshop = _panel(Vector2(1360,870))
	_label(_workshop, "Robot assembly", Vector2(90,77), 636, 37)
	_label(_workshop, "Parts inventory", Vector2(792,77), 480, 37)
	var x := 90
	for model in Catalog.MODELS:
		var width := (636.0 - 12 * (Catalog.MODELS.size()-1)) / Catalog.MODELS.size()
		var button := _button(_workshop, Catalog.MODELS[model].name, _select.bind(model), Vector2(x,142), Vector2(width,50))
		tabs[model] = button
		x += int(width) + 12
	_workshop.add_child(blueprint)
	blueprint.position = Vector2(90,214)
	_total = _label(_workshop, "", Vector2(794,141), 480, 22)
	_built = _label(_workshop, "", Vector2(794,172), 480, 18)
	var grid := GridContainer.new()
	grid.position = Vector2(794,214)
	grid.columns = state.inventory.COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_workshop.add_child(grid)
	for i in state.inventory.cells.size():
		var slot := Slot.new()
		slot.setup(state.inventory, i)
		grid.add_child(slot)
		cells.append(slot)
	_progress = _label(_workshop, "", Vector2(90,711), 260, 22)
	assemble_button = _button(_workshop, "Assemble robot", _assemble, Vector2(370,710), Vector2(356,56))
	_instruction = _label(_workshop, "", Vector2(92,773), 1176, 19)
	_done = _button(_workshop, "Done", dismiss, Vector2(936,710), Vector2(196,56))

func _make_reward() -> void:
	_reward = _panel(Vector2(680,520))
	_label(_reward, "Special delivery complete!", Vector2(42,65),596,34)
	_reward.add_child(_reward_art)
	_reward_art.size = Vector2(174,174)
	_reward_art.position = Vector2(253,124)
	_reward_art.pivot_offset = _reward_art.size / 2
	_reward_title = _label(_reward,"",Vector2(42,313),596,29)
	_label(_reward,"Added to your parts inventory",Vector2(42,355),596,20)
	_button(_reward, "Open bench", _show_bench, Vector2(100,402),Vector2(226,52))
	_button(_reward, "Next orders", dismiss, Vector2(354,402),Vector2(226,52))

func announce(id: String) -> void:
	get_tree().paused = true
	_model = id.get_slice("/",0)
	_reward_art.part = id
	_reward_title.text = Catalog.describe(id)
	_workshop.hide()
	_reward.show()
	show()
	var pop := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_reward, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 0.8)
	pop.tween_property(_reward_art, "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 0.1)
	pop.tween_property(_reward_art, "rotation", 0.0, 0.54).from(-0.7)

func open() -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	_show_bench()

func _show_bench() -> void:
	_reward.hide()
	_workshop.show()
	show()
	_select(_model)

func _select(model: String) -> void:
	if _busy:
		return
	_model = model
	blueprint.select(model,state)
	for key in tabs:
		tabs[key].modulate = Color("#ffda83") if key == model else Color.WHITE
	_refresh()

func _refresh() -> void:
	var count := state.inventory.fresh.size()
	launcher.text = "Robot bench" if count == 0 else "Robot bench (%d)" % count
	if _busy or not _workshop.visible:
		return
	for slot in cells:
		slot.active_model = _model
		slot.refresh()
	for slot in blueprint.sockets.values():
		slot.refresh()
	var installed := state.assembly.installed(_model)
	_progress.text = "%d / %d parts fitted" % [installed, Catalog.parts(_model).size()]
	for model in tabs:
		tabs[model].text = "%s   %d/%d" % [Catalog.MODELS[model].name, state.assembly.installed(model), Catalog.parts(model).size()]
	var stored := cells.size() - state.inventory.cells.count("")
	_total.text = "1 part in storage" if stored == 1 else "%d parts in storage" % stored
	_update_built_count()
	assemble_button.disabled = not state.assembly.ready_to_build(_model)
	assemble_button.modulate.a = 0.65 if assemble_button.disabled else 1.0
	_instruction.text = "Drag parts onto matching slots or double-click to fit and remove them."
	if state.special.finished() and Progress.Rewards.eligible(state.inventory).is_empty():
		_instruction.text = "Assemble a robot to make room for your special order reward."

func _update_built_count() -> void:
	_built.text = "%s robots built   %d" % [Catalog.MODELS[_model].name, state.assembly.built.get(_model,0)]

func _assemble() -> void:
	if _busy or not state.assembly.ready_to_build(_model):
		return
	_busy = true
	for button in tabs.values() + [assemble_button, _done]:
		button.disabled = true
	for slot in cells + blueprint.sockets.values():
		slot.locked = true
	state.assembly.assemble(_model)
	_progress.text = "Assembling…"
	_instruction.text = "Fitting the parts and starting the steam engine…"
	await blueprint.power_up()
	_update_built_count()
	_progress.text = "Complete!"
	_instruction.text = "%s has joined the orchard!" % Catalog.MODELS[_model].name
	await get_tree().create_timer(1.3).timeout
	_busy = false
	for button in tabs.values() + [_done]:
		button.disabled = false
	for slot in cells:
		slot.locked = false
	_select(_model)

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not get_viewport().gui_is_dragging():
			dismiss()

func dismiss() -> void:
	if _busy:
		return
	hide()
	_workshop.hide()
	_reward.hide()
	get_tree().paused = false
	closed.emit()
