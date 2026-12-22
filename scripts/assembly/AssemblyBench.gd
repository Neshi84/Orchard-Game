extends ColorRect

signal closed
signal claim_requested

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
var _restoration: Panel
var _choose_buttons := {}
var _claim_on_choice := false
var _track: Button
var _reward_note: Label
var customizer := preload("res://scripts/assembly/RobotCustomizer.gd").new()
var _custom_panel: Panel
var _custom_tab: Button

func setup(progress: Progress, controls: VBoxContainer, crew) -> void:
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
	_custom_panel = _panel(_workshop.size)
	_custom_panel.add_child(customizer)
	customizer.setup(self, crew)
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
	var tab := _button(_workshop, "Assembly", func(): pass, Vector2(90,76), Vector2(310,50))
	tab.disabled = true
	tab.modulate = Color("#ffda83")
	_custom_tab = _button(_workshop, "Customize", customize, Vector2(412,76), Vector2(314,50))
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
	_track = _button(_workshop, "", _track_model, Vector2(794,710), Vector2(294,56))
	_done = _button(_workshop, "Done", dismiss, Vector2(1104,710), Vector2(168,56))

func _make_restoration() -> void:
	var width := 160.0 + 470.0 * Catalog.MODELS.size()
	_restoration = _panel(Vector2(width, 864))
	_label(_restoration, "Your first restoration", Vector2(60,77), width - 120, 38)
	_label(_restoration, "Professor Cog found a spare frame. Which helper will you restore?", Vector2(60,131), width - 120, 21)
	var x := 110.0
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
	_label(_restoration, "Your first frame comes with four parts fitted. Earn the rest from special orders.",
		Vector2(60,698), width - 120, 19)
	_button(_restoration, "Customize crew", customize, Vector2(width / 2 - 244,742), Vector2(232,48))
	_button(_restoration, "Decide later", dismiss, Vector2(width / 2 + 12,742), Vector2(232,48))

func _start_project(model: String) -> void:
	if not state.can_restore_frame() or not state.select_blueprint(model):
		return
	_model = model
	_restoration.hide()
	_restoration.queue_free()
	_restoration = null
	_choose_buttons.clear()
	if _claim_on_choice and state.special.finished() and state.missing(model) > 0:
		_claim_on_choice = false
		claim_requested.emit()
	else:
		_show_bench()
		for id in Catalog.frame(model):
			var socket: Control = blueprint.sockets[id]
			socket.pivot_offset = socket.size / 2
			var pop := socket.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(socket, "scale", Vector2.ONE, 0.42).from(Vector2.ONE * 0.45)

func _track_model() -> void:
	if not _busy and state.select_blueprint(_model):
		_refresh()

func _make_reward() -> void:
	_reward = _panel(Vector2(680,520))
	_label(_reward, "Special delivery complete!", Vector2(42,65),596,34)
	_reward.add_child(_reward_art)
	_reward_art.size = Vector2(174,174)
	_reward_art.position = Vector2(253,124)
	_reward_art.pivot_offset = _reward_art.size / 2
	_reward_title = _label(_reward,"",Vector2(42,313),596,29)
	_reward_note = _label(_reward,"",Vector2(42,355),596,20)
	_button(_reward, "Open bench", _show_bench, Vector2(100,402),Vector2(226,52))
	_button(_reward, "Back to orchard", dismiss, Vector2(354,402),Vector2(226,52))

func announce(id: String) -> void:
	get_tree().paused = true
	_model = id.get_slice("/",0)
	_reward_art.part = id
	_reward_title.text = Catalog.describe(id)
	_reward_note.text = "%s collected  •  Added to storage" % state.collection_progress(_model)
	if state.missing(_model) == 0:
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
	if _restoration:
		_restoration.hide()
	_workshop.hide()
	_reward.hide()
	_custom_panel.show()
	show()
	customizer.select_robot(robot if robot else customizer.crew.game._helpers[0])

func show_assembly() -> void:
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
		tabs[model].text = "%s   %s owned" % [Catalog.MODELS[model].name, state.collection_progress(model)]
	var stored := cells.size() - state.inventory.cells.count("")
	var target: String = Catalog.MODELS[state.blueprint].name if state.blueprint else "All models"
	_total.text = "Special orders   •   " + target
	_update_built_count(stored)
	var tracking := state.blueprint == _model
	_track.text = ("Tracking " if tracking else "Track ") + Catalog.MODELS[_model].name
	_track.disabled = tracking
	_track.tooltip_text = "Special orders give a random missing part for the tracked blueprint."
	_track.modulate = Color("#ffda83") if tracking else Color.WHITE
	assemble_button.disabled = not state.assembly.ready_to_build(_model)
	assemble_button.modulate.a = 0.65 if assemble_button.disabled else 1.0
	_instruction.text = "Drag parts onto matching slots or double-click to fit and remove them."
	if not tracking:
		_instruction.text = "Track this blueprint to earn its missing parts. You keep every piece when switching."
	elif state.missing(_model) == 0:
		_instruction.text = "Set complete! Fit the remaining parts and assemble, or track another blueprint."
	elif state.restored_frame == _model and state.assembly.built.get(_model, 0) == 0:
		var remaining := state.missing(_model)
		var items := "part" if remaining == 1 else "parts"
		_instruction.text = "%d more %s to restore %s. Each special order earns one. Double-click a part to fit it." % [remaining, items, target]

func _update_built_count(stored: int) -> void:
	_built.text = "%d stored   •   %s built   %d" % [stored, Catalog.MODELS[_model].name, state.assembly.built.get(_model,0)]

func _assemble() -> void:
	if _busy or not state.assembly.ready_to_build(_model):
		return
	_busy = true
	for button in tabs.values() + [assemble_button, _done, _track, _custom_tab]:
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
	for button in tabs.values() + [_done, _custom_tab]:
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
	_custom_panel.hide()
	customizer.nickname.release_focus()
	_claim_on_choice = false
	if _restoration:
		_restoration.hide()
	_workshop.hide()
	_reward.hide()
	get_tree().paused = false
	closed.emit()
