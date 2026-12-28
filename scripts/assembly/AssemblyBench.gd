extends ColorRect

signal closed
signal claim_requested

const Catalog = preload("res://scripts/assembly/RobotCatalog.gd")
const Progress = preload("res://scripts/assembly/WorkshopProgress.gd")
const Art = preload("res://scripts/assembly/PartArt.gd")
const Slot = preload("res://scripts/assembly/PartSlot.gd")
const Blueprint = preload("res://scripts/assembly/Blueprint.gd")
const Customizer = preload("res://scripts/assembly/RobotCustomizer.gd")

# Both pages share the same content area. Allow extra space for the curved
# copper corners without scaling the controls or the robot portraits.
const PAGE_SIZE := Vector2(1360, 870)
const PAGE_MARGIN := Vector2(64, 40)
const HEADER_INSET := Vector2(90, 76)

var _rim := ShaderMaterial.new()
var state: Progress
var blueprint := Blueprint.new()
var cells: Array[Slot] = []
var _blueprint_title: Label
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
var _close: Button
var _busy := false
var _model := "rivet"
var _restoration: Panel
var _choose_buttons := {}
var _claim_on_choice := false
var _drawer: Button
var _reward_open: Button
var _reward_note: Label
var customizer: Customizer
var _crew: Customizer.Crew
var _custom_panel: Panel
var _custom_tab: Button

func setup(progress: Progress, controls: VBoxContainer, crew) -> void:
	name = "AssemblyBench"
	state = progress
	_crew = crew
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
	_rim.shader = preload("res://assets/workshop_frame.gdshader")
	_make_bench()
	_make_reward()
	state.inventory.changed.connect(_refresh)
	_refresh()

func _panel(dim: Vector2, margin: Vector2) -> Panel:
	var panel := Panel.new()
	panel.material = _rim
	var frame := theme.get_stylebox("panel", "PopupPanel").duplicate() as StyleBoxTexture
	frame.expand_margin_left = margin.x
	frame.expand_margin_right = margin.x
	frame.expand_margin_top = margin.y
	frame.expand_margin_bottom = margin.y
	panel.add_theme_stylebox_override("panel", frame)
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

func _close_button(panel: Panel, inset: Vector2) -> Button:
	var dim := Vector2(50,50)
	var at := Vector2(panel.size.x - inset.x - dim.x, inset.y)
	var button := _button(panel, "×", dismiss, at, dim)
	button.name = "Close"
	button.tooltip_text = "Close (Esc)"
	button.accessibility_name = "Close workshop"
	button.add_theme_font_size_override("font_size", 33)
	var colors := {"normal": "#a7371e", "hover": "#cc4824", "pressed": "#792415", "disabled": "#84563a"}
	for mode in colors:
		var cap := StyleBoxFlat.new()
		cap.bg_color = Color(colors[mode])
		cap.set_corner_radius_all(25)
		cap.set_border_width_all(3)
		cap.border_color = Color("#f4b951")
		cap.shadow_color = Color("#602807")
		cap.shadow_offset = Vector2(0, 1)
		cap.shadow_size = 2
		button.add_theme_stylebox_override(mode, cap)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(25)
	focus.set_border_width_all(3)
	focus.border_color = Color("#fff7c9")
	button.add_theme_stylebox_override("focus", focus)
	return button

func _make_bench() -> void:
	_workshop = _panel(PAGE_SIZE, PAGE_MARGIN)
	var tab := _button(_workshop, "Assembly", func(): pass, HEADER_INSET, Vector2(310,50))
	tab.disabled = true
	tab.modulate = Color("#ffda83")
	_custom_tab = _button(_workshop, "Customize", customize, Vector2(412,76), Vector2(314,50))
	_label(_workshop, "Parts inventory", Vector2(792,77), 480, 37)
	_blueprint_title = _label(_workshop, "", Vector2(90,148), 636, 30)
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
	_drawer = _button(_workshop, "", customize, Vector2(794,710), Vector2(294,56))
	_done = _button(_workshop, "Done", dismiss, Vector2(1104,710), Vector2(168,56))
	_close = _close_button(_workshop, HEADER_INSET)

func _make_restoration() -> void:
	var width := 806.0
	_restoration = _panel(Vector2(width, 864), Vector2(32, 22))
	_label(_restoration, "Your first restoration", Vector2(60,77), width - 120, 38)
	_label(_restoration, "Professor Cog found a spare Rivet frame.", Vector2(60,131), width - 120, 21)
	var x := (width - 410.0) / 2
	for model in Catalog.MODELS:
		var info: Dictionary = Catalog.MODELS[model]
		var preview := Blueprint.new()
		_restoration.add_child(preview)
		preview.position = Vector2(x,185)
		preview.scale = Vector2.ONE * (410.0 / preview.size.x)
		preview.show_robot(model)
		var nameplate := _label(_restoration, info.name, Vector2(x,199), 410, 27)
		nameplate.add_theme_color_override("font_color", Color("#ffda87"))
		_label(_restoration, info.job, Vector2(x,506), 410, 21)
		var frame := Catalog.frame(model)
		var start := x + (410 - frame.size() * 66) / 2.0
		for i in frame.size():
			var icon := Art.new()
			icon.part = frame[i]
			icon.size = Vector2(54,54)
			icon.position = Vector2(start + i * 66 + 6,549)
			_restoration.add_child(icon)
		_choose_buttons[model] = _button(_restoration, "Restore " + info.name,
			_start_project.bind(model), Vector2(x+40,620), Vector2(330,55))
		x += 470
	_label(_restoration, "Four parts are fitted. Special orders award parts or attachments.",
		Vector2(60,698), width - 120, 19)
	_button(_restoration, "Customize crew", customize, Vector2(width / 2 - 244,742), Vector2(232,48))
	_button(_restoration, "Decide later", dismiss, Vector2(width / 2 + 12,742), Vector2(232,48))
	_close_button(_restoration, Vector2(97, 77))

func _start_project(model: String) -> void:
	if not state.can_restore_frame() or not state.select_blueprint(model):
		return
	_model = model
	_restoration.hide()
	_restoration.queue_free()
	_restoration = null
	_choose_buttons.clear()
	if _claim_on_choice and state.special.finished() and state.has_reward():
		_claim_on_choice = false
		claim_requested.emit()
	else:
		_show_bench()
		for id in Catalog.frame(model):
			var socket: Control = blueprint.sockets[id]
			socket.pivot_offset = socket.size / 2
			var pop := socket.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(socket, "scale", Vector2.ONE, 0.42).from(Vector2.ONE * 0.45)

func _make_reward() -> void:
	_reward = _panel(Vector2(680,520), Vector2(38, 20))
	_label(_reward, "Special delivery complete!", Vector2(42,65),596,34)
	_reward.add_child(_reward_art)
	_reward_art.size = Vector2(174,174)
	_reward_art.position = Vector2(253,124)
	_reward_art.pivot_offset = _reward_art.size / 2
	_reward_title = _label(_reward,"",Vector2(42,313),596,29)
	_reward_note = _label(_reward,"",Vector2(42,355),596,20)
	_reward_open = _button(_reward, "Open bench", _open_reward, Vector2(100,402),Vector2(226,52))
	_button(_reward, "Back to orchard", dismiss, Vector2(354,402),Vector2(226,52))
	_close_button(_reward, Vector2(42, 62))

func _open_reward() -> void:
	if Catalog.Attachments.is_reward(_reward_art.part):
		customize()
	else:
		_show_bench()

func announce(id: String) -> void:
	get_tree().paused = true
	var attachment := Catalog.Attachments.is_reward(id)
	_reward_open.text = "Customize" if attachment else "Open bench"
	_reward_art.part = id
	_reward_title.text = Catalog.describe(id)
	_reward_note.text = "%s collected  •  Added to storage" % state.collection_progress(_model)
	if attachment:
		_reward_note.text = "Added to the drawer. Equip it on any Rivet."
	elif state.missing(_model) == 0:
		_reward_note.text = "Set complete! Fit the parts at the bench."
	_workshop.hide()
	_reward.show()
	show()
	var pop := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_reward, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 0.8)
	pop.tween_property(_reward_art, "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 0.1)
	pop.tween_property(_reward_art, "rotation", 0.0, 0.54).from(-0.7)

func open(claim_on_choice := false) -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	_claim_on_choice = claim_on_choice
	show_assembly()

func customize(robot: Node2D = null) -> void:
	if _busy:
		return
	get_tree().paused = true
	if not _custom_panel:
		_custom_panel = _panel(PAGE_SIZE, PAGE_MARGIN)
		customizer = Customizer.new()
		_custom_panel.add_child(customizer)
		customizer.setup(self, _crew)
		_close_button(_custom_panel, HEADER_INSET)
	if _restoration:
		_restoration.hide()
	_workshop.hide()
	_reward.hide()
	_custom_panel.show()
	show()
	customizer.select_robot(robot if robot else _crew.game._helpers[0])

func show_assembly() -> void:
	if _custom_panel:
		_custom_panel.hide()
	if state.can_restore_frame():
		if not _restoration:
			_make_restoration()
		_restoration.show()
		show()
		return
	if state.blueprint:
		_model = state.blueprint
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
	_blueprint_title.text = "Rivet   •   %s parts owned" % state.collection_progress(_model)
	_total.text = "Construction parts"
	_update_built_count(cells.size() - state.inventory.cells.count(""))
	var spares := 0
	for amount in state.inventory.spares.values():
		spares += amount
	_drawer.text = "Spare upgrades   × %d" % spares
	_drawer.tooltip_text = "Open Customize to build, swap and remove upgrades."
	assemble_button.disabled = not state.assembly.ready_to_build(_model)
	assemble_button.modulate.a = 0.65 if assemble_button.disabled else 1.0
	_instruction.text = "Drag parts onto matching slots or double-click to fit and remove them."
	if state.missing(_model) == 0:
		_instruction.text = "Fit all seven parts to build Rivet. Open Customize to change the tool on each arm."
	elif state.restored_frame == _model and state.assembly.built.get(_model, 0) == 0:
		_instruction.text = "Double-click a part to fit it. Complete special orders to collect the missing parts and attachments."

func _update_built_count(stored: int) -> void:
	_built.text = "%d stored   •   %s built   %d" % [stored, Catalog.MODELS[_model].name, state.assembly.built.get(_model,0)]

func _assemble() -> void:
	if _busy or not state.assembly.ready_to_build(_model):
		return
	_busy = true
	for button in [assemble_button, _done, _close, _drawer, _custom_tab]:
		button.disabled = true
	for slot in cells + blueprint.sockets.values():
		slot.locked = true
	state.assembly.assemble(_model)
	_progress.text = "Assembling…"
	_instruction.text = "Fitting the parts and starting the steam engine…"
	await blueprint.power_up()
	_update_built_count(cells.size() - state.inventory.cells.count(""))
	_progress.text = "Complete!"
	_instruction.text = "%s has joined the orchard!" % Catalog.MODELS[_model].name
	await get_tree().create_timer(1.3).timeout
	_busy = false
	for button in [_done, _close, _drawer, _custom_tab]:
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
	if _custom_panel:
		_custom_panel.hide()
		customizer.nickname.release_focus()
	_claim_on_choice = false
	if _restoration:
		_restoration.hide()
	_workshop.hide()
	_reward.hide()
	get_tree().paused = false
	closed.emit()
