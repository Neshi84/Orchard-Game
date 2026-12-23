extends Control

## Fitting and paint use the same animated portrait as the assembly blueprint.
const Blueprint = preload("res://scripts/assembly/Blueprint.gd")
const Gear = preload("res://scripts/assembly/RobotGear.gd")
const GearArt = preload("res://scripts/assembly/GearArt.gd")
const Crew = preload("res://scripts/OrchardCrew.gd")

var crew: Crew
var selected: Node2D
var preview := Blueprint.new()
var nickname := LineEdit.new()
var actions := {}
var swatches := {}
var _rows := {}
var _counts := {}
var _title: Label
var _wallet: Label
var _hint: Label
var _paint_name: Label

func setup(bench, assignments: Crew) -> void:
	crew = assignments
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bench._button(self, "Assembly", bench.show_assembly, Vector2(90, 76), Vector2(310, 50))
	var tab: Button = bench._button(self, "Customize", func(): pass, Vector2(412, 76), Vector2(314, 50))
	tab.disabled = true
	tab.modulate = Color("#ffda83")
	bench._label(self, "Upgrade parts", Vector2(766, 79), 284, 32)
	_wallet = bench._label(self, "", Vector2(1076, 84), 198, 25)
	bench._button(self, "‹", _cycle.bind(-1), Vector2(90, 144), Vector2(65, 46))
	_title = bench._label(self, "", Vector2(162, 149), 492, 24)
	bench._button(self, "›", _cycle.bind(1), Vector2(661, 144), Vector2(65, 46))
	preview.position = Vector2(90, 214)
	add_child(preview)
	bench._label(self, "Name", Vector2(90, 721), 100, 23)
	nickname.position = Vector2(199, 714)
	nickname.size = Vector2(527, 49)
	nickname.max_length = Gear.NAME_LIMIT
	nickname.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nickname.add_theme_stylebox_override("normal", _box("#fff1ca", "#9d6030", 2))
	nickname.add_theme_color_override("font_color", Color("#482614"))
	nickname.add_theme_color_override("font_placeholder_color", Color("#966239"))
	nickname.add_theme_color_override("caret_color", Color("#532711"))
	nickname.text_changed.connect(_renamed)
	nickname.text_submitted.connect(func(_value): nickname.release_focus())
	add_child(nickname)
	_make_row(bench, "tracks", 142)
	_make_row(bench, "vacuum", 255)
	_make_row(bench, "shaker", 255)
	_make_row(bench, "twin", 368)
	_make_row(bench, "experimental", 481)
	_paint_name = bench._label(self, "", Vector2(773, 594), 488, 23)
	var x := 785
	for paint in Gear.PAINTS:
		var button: Button = bench._button(self, "", _paint.bind(paint), Vector2(x, 637), Vector2(52, 48))
		button.tooltip_text = paint
		swatches[paint] = button
		x += 68
	bench._button(self, "Done", bench.dismiss, Vector2(1092, 710), Vector2(182, 55))
	_hint = bench._label(self, "", Vector2(745, 707), 337, 18)
	_hint.size.y = 60
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bench._label(self, "One engine per robot. Swapping returns the old engine to the shared drawer. Refitting is free.", Vector2(86, 781), 1188, 18)

func _box(fill: Color, border: Color, thickness: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(thickness)
	box.set_corner_radius_all(10)
	return box

func _make_row(bench, part: String, y: float) -> void:
	var info: Dictionary = Gear.ITEMS[part]
	var row := Panel.new()
	row.position = Vector2(761, y)
	row.size = Vector2(512, 106)
	add_child(row)
	_rows[part] = row
	var icon := GearArt.new(part)
	icon.position = Vector2(63, 52)
	match part:
		"tracks": icon.scale = Vector2.ONE * 0.92
		"vacuum": icon.position = Vector2(20, 37)
		"shaker":
			icon.position = Vector2(37, 53)
			icon.grip = 0.62
			icon.scale = Vector2.ONE * 1.45
		"twin": icon.scale = Vector2.ONE * 1.6
		"experimental":
			icon.scale = Vector2.ONE * 1.36
			icon.position.y = 62
	row.add_child(icon)
	var title: Label = bench._label(row, info.title, Vector2(122, 4), 382, 23)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var description: Label = bench._label(row, info.effect, Vector2(122, 33), 382, 18)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var count: Label = bench._label(row, "", Vector2(122, 68), 169, 17)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_counts[part] = count
	var action: Button = bench._button(row, "", _toggle.bind(part), Vector2(292, 59), Vector2(203, 39))
	action.add_theme_font_size_override("font_size", 19)
	action.mouse_entered.connect(_preview_change.bind(part))
	action.mouse_exited.connect(_preview_change.bind(""))
	actions[part] = action

func select_robot(robot: Node2D) -> void:
	nickname.release_focus()
	selected = robot
	var data := crew.gear.profile(robot)
	_title.text = "%s   •   %s" % [robot.get_meta("crew_id"),
		"Ground collector" if robot.get_meta("model") == "kettle" else "Tree picker"]
	nickname.placeholder_text = robot.get_meta("crew_id")
	nickname.text = data.nickname
	preview.show_robot(robot.get_meta("model"))
	for part in actions:
		_rows[part].visible = crew.gear.compatible(robot, part)
	_refresh()

func _cycle(step: int) -> void:
	var robots: Array = crew.game._helpers
	select_robot(robots[posmod(robots.find(selected) + step, robots.size())])

func _renamed(value: String) -> void:
	crew.gear.profile(selected).nickname = value.strip_edges()
	crew.game.request_save()

func _paint(paint: String) -> void:
	crew.gear.profile(selected).paint = paint
	crew.gear.apply_to(selected)
	crew.game.request_save()
	_refresh()

func _toggle(part: String) -> void:
	if crew.gear.toggle(crew.game, selected, part):
		_refresh()
		var pop := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(preview.portrait, "scale", Vector2.ONE * 2.1, 0.25).from(Vector2.ONE * 1.94)

func _refresh() -> void:
	var data := crew.gear.profile(selected)
	_wallet.text = "%d gold" % crew.game.gold
	for part in actions:
		if not _rows[part].visible:
			continue
		var equipped: bool = part in data.parts
		var cost := crew.gear.price(selected, part)
		var button: Button = actions[part]
		var available: int = crew.gear.spares.get(part, 0)
		button.disabled = cost > crew.game.gold
		button.modulate.a = 0.83 if button.disabled else 1.0
		if equipped:
			button.text = "Remove"
			_counts[part].text = "Fitted"
		elif available:
			button.text = "Fit for free"
			_counts[part].text = "In drawer × %d" % available
		else:
			button.text = "Build & fit · %d" % cost
			_counts[part].text = "Need %d gold" % (cost - crew.game.gold) if button.disabled else "Ready to build"
		_rows[part].add_theme_stylebox_override("panel", _box("#e6dea2", "#66712c", 2) if equipped else _box("#ffe5ad94", "#b4733699", 2))
	_paint_name.text = "Boiler paint   •   " + data.paint
	for key in swatches:
		var button: Button = swatches[key]
		var active: bool = key == data.paint
		var color: Color = Gear.PAINTS[key]
		if key == "Original":
			color = Color("#af4e21") if selected.get_meta("model") == "kettle" else Color("#b52422")
		for state in ["normal", "hover", "pressed"]:
			var style := _box(color.lightened(0.18) if state == "hover" else color, "#462316", 4 if active else 2)
			style.set_corner_radius_all(23)
			button.add_theme_stylebox_override(state, style)
		button.text = "●" if active else ""
	_preview_change("")

func _preview_change(part: String) -> void:
	if not selected or not preview.portrait:
		return
	var data := crew.gear.profile(selected)
	var parts: Array = data.parts.duplicate()
	var previewing := part != "" and part not in parts and crew.gear.compatible(selected, part)
	if previewing:
		parts.erase(Gear.displaced(parts, part))
		parts.append(part)
	if "experimental" in parts and "vacuum" in parts:
		_hint.text = "Vacuum spin\nUp to %d fruit per burst" % preview.portrait.artwork.boost.MAX_FRUIT
	elif previewing:
		_hint.text = "Previewing\n" + Gear.ITEMS[part].title
	elif "experimental" in parts:
		_hint.text = "Add a steam vacuum\nto unlock the spin!" if selected.get_meta("model") == "kettle" else "Random bursts\n3× travel speed"
	elif parts.size() == 3:
		_hint.text = "Travel speed +50%\nTool speed +30%"
	else:
		_hint.text = "Hover over a build button\nto try a part."
	preview.portrait.artwork.boost.preview = true
	preview.portrait.configure(parts, Gear.PAINTS[data.paint])

func _process(delta: float) -> void:
	if is_visible_in_tree() and preview.portrait:
		var art = preview.portrait.artwork
		art.boost.tick(delta, true)
		var tracks: GearArt = art.tracks
		if tracks.visible:
			tracks.roll(delta * 43.0 * art.boost.speed)
