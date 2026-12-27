extends Control

## Fitting and paint use the same animated portrait as the assembly blueprint.
const Blueprint = preload("res://scripts/assembly/Blueprint.gd")
const Gear = preload("res://scripts/assembly/RobotGear.gd")
const GearArt = preload("res://scripts/assembly/GearArt.gd")
const Crew = preload("res://scripts/OrchardCrew.gd")

const Attachments = preload("res://scripts/assembly/AttachmentCatalog.gd")
const PartArt = preload("res://scripts/assembly/PartArt.gd")
const Head = preload("res://scripts/robots/RivetHead.gd")
const PORTRAIT_SCALE := 1.63
var head_buttons := {}
var _head_name: Label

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
	bench._button(self, "Assembly", bench.show_assembly, bench.HEADER_INSET, Vector2(310, 50))
	var tab: Button = bench._button(self, "Customize", func(): pass, Vector2(412, 76), Vector2(314, 50))
	tab.disabled = true
	tab.modulate = Color("#ffda83")
	bench._label(self, "Upgrade parts", Vector2(761, 79), 264, 32)
	_wallet = bench._label(self, "", Vector2(1026, 84), 182, 25)
	_wallet.clip_text = true
	_wallet.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_wallet.mouse_filter = MOUSE_FILTER_PASS
	bench._button(self, "‹", _cycle.bind(-1), Vector2(90, 144), Vector2(65, 46))
	_title = bench._label(self, "", Vector2(162, 149), 492, 24)
	bench._button(self, "›", _cycle.bind(1), Vector2(661, 144), Vector2(65, 46))
	preview.position = Vector2(90, 214)
	preview.preview_width = 412
	add_child(preview)
	preview.size.y = 360
	_make_heads(bench)
	bench._label(self, "Name", Vector2(90, 595), 100, 23)
	nickname.position = Vector2(199, 588)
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
	var y := 142
	for part in Gear.ITEMS:
		_make_row(bench, part, y)
		y += 89
	_paint_name = bench._label(self, "", Vector2(87, 661), 180, 19)
	var x := 275
	for paint in Gear.PAINTS:
		var button: Button = bench._button(self, "", _paint.bind(paint), Vector2(x, 649), Vector2(52, 48))
		button.tooltip_text = paint
		swatches[paint] = button
		x += 66
	bench._button(self, "Done", bench.dismiss, Vector2(542, 711), Vector2(182, 55))
	_hint = bench._label(self, "", Vector2(90, 706), 432, 19)
	_hint.size.y = 60
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bench._label(self, "Choose one right arm and one engine. Swapped parts go back in the drawer.", Vector2(86, 781), 1188, 18)

func _make_heads(bench) -> void:
	_head_name = bench._label(preview, "", Vector2(416, 15), 204, 18)
	_head_name.add_theme_color_override("font_color", Color("#ffe4a8"))
	var i := 0
	for style in Head.STYLES:
		var at := Vector2(429 + (i % 2) * 96, 47 + (i / 2) * 74)
		if i == Head.STYLES.size() - 1 and i % 2 == 0:
			at.x += 48
		var button: Button = bench._button(preview, "", _choose_head.bind(style), at, Vector2(87, 66))
		button.tooltip_text = Head.STYLES[style]
		button.add_theme_stylebox_override("hover", _box("#356277", "#ffe3a2", 2))
		button.add_theme_stylebox_override("pressed", _box("#82512a", "#ffdc82", 3))
		var icon := Head.new()
		icon.style = style
		# Leave space above the silhouette for the fan and steam.
		var tall: bool = style in ["steam","vane"]
		icon.scale = Vector2.ONE * (0.74 if style == Head.DEFAULT else (0.56 if tall else 0.61))
		icon.position = Vector2(43.5, 33 if style == Head.DEFAULT else 41)
		button.add_child(icon)
		head_buttons[style] = button
		i += 1

func _choose_head(style: String) -> void:
	crew.gear.set_head(selected, style)
	crew.game.request_save()
	_refresh()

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
	row.size = Vector2(512, 84)
	add_child(row)
	_rows[part] = row
	if info.has("icon"):
		var icon := PartArt.new()
		icon.part = "attachment/" + part
		icon.position = Vector2(14, 8)
		icon.size = Vector2(68, 68)
		row.add_child(icon)
	else:
		var icon := GearArt.new(part)
		icon.position = Vector2(48, 42)
		match part:
			"tracks": icon.scale = Vector2.ONE * 0.73
			"vacuum":
				icon.position = Vector2(16, 28)
				icon.scale = Vector2.ONE * 0.83
			"shaker":
				icon.position.x = 29
				icon.grip = 0.62
				icon.scale = Vector2.ONE * 1.15
			"twin": icon.scale = Vector2.ONE * 1.33
			"experimental":
				icon.scale = Vector2.ONE * 1.1
				icon.position.y = 49
		row.add_child(icon)
	var title: Label = bench._label(row, info.title, Vector2(100, 0), 395, 21)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var description: Label = bench._label(row, info.effect, Vector2(100, 26), 403, 16)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var count: Label = bench._label(row, "", Vector2(100, 53), 198, 16)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_counts[part] = count
	var action: Button = bench._button(row, "", _toggle.bind(part), Vector2(306, 46), Vector2(194, 33))
	action.add_theme_font_size_override("font_size", 17)
	action.mouse_entered.connect(_preview_change.bind(part))
	action.mouse_exited.connect(_preview_change.bind(""))
	actions[part] = action

func select_robot(robot: Node2D) -> void:
	nickname.release_focus()
	selected = robot
	var data := crew.gear.profile(robot)
	nickname.placeholder_text = robot.get_meta("crew_id")
	nickname.text = data.nickname
	preview.show_robot(robot.get_meta("model"))
	preview.portrait.position = Vector2(preview.preview_width * 0.5, 324)
	preview.portrait.scale = Vector2.ONE * PORTRAIT_SCALE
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
		pop.tween_property(preview.portrait, "scale", Vector2.ONE * PORTRAIT_SCALE, 0.25).from(Vector2.ONE * (PORTRAIT_SCALE - 0.12))

func _refresh() -> void:
	var data := crew.gear.profile(selected)
	_title.text = "%s   •   %s" % [selected.get_meta("crew_id"), crew.gear.tool_name(selected)]
	_title.add_theme_font_size_override("font_size", 20 if _title.text.length() > 31 else 24)
	_head_name.text = "Head  •  " + Head.STYLES[data.head]
	for style in head_buttons:
		var active: bool = style == data.head
		var tile := _box("#714326", "#ffd472", 3) if active else _box("#183e51", "#558295", 2)
		head_buttons[style].add_theme_stylebox_override("normal", tile)
	_wallet.text = "%d gold" % crew.game.gold
	_wallet.tooltip_text = _wallet.text
	for part in actions:
		var equipped: bool = part in data.parts
		var cost := crew.gear.price(selected, part)
		var button: Button = actions[part]
		var available: int = crew.gear.spares.get(part, 0)
		button.disabled = cost > crew.game.gold
		button.modulate.a = 0.83 if button.disabled else 1.0
		var slot: String = Gear.ITEMS[part].get("slot", "")
		var status := slot.capitalize() + " arm" if slot else "Ready to build"
		var old := Gear.displaced(data.parts, part)
		button.tooltip_text = "Returns %s to the drawer." % Gear.ITEMS[old].title if old else Gear.ITEMS[part].effect
		if equipped:
			button.text = "Remove"
			status = status + "  •  Fitted" if slot else "Fitted"
		elif available:
			button.text = "Fit for free"
			status = "In drawer × %d" % available
			if crew.gear.inventory.fresh.has("attachment/" + part):
				status += "  •  NEW"
		else:
			button.text = "Build & fit · %d" % cost
			if button.disabled:
				status = "Need %d more gold" % (cost - crew.game.gold)
		_counts[part].text = status
		_rows[part].add_theme_stylebox_override("panel", _box("#e6dea2", "#66712c", 2) if equipped else _box("#ffe5ad94", "#b4733699", 2))
	_paint_name.text = "Paint  •  " + data.paint
	for key in swatches:
		var button: Button = swatches[key]
		var active: bool = key == data.paint
		var color: Color = Gear.PAINTS[key]
		if key == "Original":
			color = Color("#b52422")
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
	if part:
		var old := Gear.displaced(parts, part)
		if part in parts:
			parts.erase(part)
			_hint.text = "Preview without " + Gear.ITEMS[part].title
		else:
			parts.erase(old)
			parts.append(part)
			_hint.text = "Previewing " + Gear.ITEMS[part].title
			if old:
				_hint.text += "\nReplaces " + Gear.ITEMS[old].title
	elif "experimental" in parts and "vacuum" in parts:
		_hint.text = "Vacuum burst\nUp to %d fruit per burst" % preview.portrait.artwork.boost.MAX_FRUIT
	elif "shaker" in parts:
		_hint.text = "Ripe fruit falls into the bucket." if "bucket" in parts else "Ripe fruit falls to the ground."
	elif not Attachments.fitted(parts, Attachments.RIGHT):
		_hint.text = "Gathers fallen fruit one at a time.\nHover over an upgrade to preview it."
	else:
		_hint.text = "Hover over an upgrade to preview it."
	preview.portrait.artwork.boost.preview = true
	preview.portrait.configure(parts, Gear.PAINTS[data.paint], data.head)

func _process(delta: float) -> void:
	if is_visible_in_tree() and preview.portrait:
		var art = preview.portrait.artwork
		art.boost.tick(delta, true)
		var tracks: GearArt = art.tracks
		if tracks.visible:
			tracks.roll(delta * 43.0 * art.boost.speed)
