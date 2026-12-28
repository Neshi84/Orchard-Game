extends Node2D

## The den holds finds until they are searched. Dropped finds are picked up
## separately and never enter the stash a second time.
signal reward(kind: String)
signal changed

const COIN = preload("res://assets/gold_coin.svg")
const TAIL = preload("res://assets/fox.png")
const THEME = preload("res://assets/robot_picker_theme.tres")
const LANTERNS := [Color("#ffac35"), Color("#5ce2ee"), Color("#ff738c")]
const EFFECT_BOUNDS := Rect2(-145, -190, 350, 190)
const INK := Color("#45210f")

var stash: Array[String] = []
var lanterns := 0
var away := false
var _time := 0.0
var _blink := 0.0
var _had_decorations := false
var _button := Button.new()
var _search := Button.new()
var _toast := Label.new()
var _fade: Tween
var _tail := Polygon2D.new()
var _camera: Camera2D
var _prizes: Array[String] = []

func setup(controls: VBoxContainer, camera: Camera2D) -> void:
	_camera = camera
	for button in [_button, _search]:
		button.theme = THEME
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.custom_minimum_size = Vector2(234, 50)
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_button.icon = TAIL
	_button.expand_icon = true
	_button.add_theme_constant_override("icon_max_width", 56)
	_button.pressed.connect(func(): _camera.pan_to(global_position.x))
	controls.add_child(_button)
	_search.position = Vector2(-117, -267)
	_search.pressed.connect(search)
	add_child(_search)
	_refresh()
	controls.get_parent().add_child(_toast)
	_toast.theme = THEME
	_toast.add_theme_stylebox_override("normal", THEME.get_stylebox("normal", "Button"))
	_toast.add_theme_color_override("font_color", Color("#fff2bd"))
	_toast.add_theme_font_size_override("font_size", 25)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.hide()
	# Follow the outline of the original tail and pivot it inside the opening.
	var cut := PackedVector2Array([Vector2(18,186), Vector2(573,181), Vector2(701,347),
		Vector2(679,468), Vector2(493,586), Vector2(412,698), Vector2(23,683)])
	_tail.uv = cut
	_tail.polygon = Transform2D(0, Vector2(-677,-393)) * cut
	var shade := PackedColorArray()
	for point in cut:
		shade.append(Color.WHITE.lerp(Color.TRANSPARENT, smoothstep(395, 665, point.x)))
	_tail.vertex_colors = shade
	_tail.texture = TAIL
	_tail.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tail.scale = Vector2.ONE * 0.115
	_tail.position = Vector2(12,-46)
	add_child(_tail)

func next_find() -> String:
	if _prizes.is_empty():
		_prizes.assign(["gold", "fertilizer", "sapling", "lantern", "gold"])
		_prizes.shuffle()
	var item: String = _prizes.pop_back()
	return "gold" if item == "lantern" and lanterns >= LANTERNS.size() else item

func _refresh() -> void:
	_button.visible = not stash.is_empty()
	_search.visible = _button.visible
	_button.text = "Fox den  ×%d" % stash.size()
	_button.tooltip_text = "Go to the sparkling den to search it"
	_search.text = "Search den  ×%d" % stash.size()

func deposit(item: String) -> void:
	if not item.is_empty():
		stash.append(item)
		_refresh()
		changed.emit()

func search() -> void:
	if stash.is_empty():
		return
	var received := PackedStringArray()
	while not stash.is_empty():
		received.append(_grant(stash.pop_front()))
	_refresh()
	_notify(received)
	changed.emit()

func _grant(item: String) -> String:
	if item == "lantern" and lanterns == LANTERNS.size():
		item = "gold"
	if item == "lantern":
		lanterns += 1
	reward.emit(item)
	return {"lantern":"Den lantern", "gold":"+5 gold", "fertilizer":"Fertilizer", "sapling":"Sunburst apple sapling"}[item]

func _notify(items: PackedStringArray) -> void:
	if _fade:
		_fade.kill()
	var counts := {}
	for item in items:
		counts[item] = counts.get(item, 0) + 1
	var lines := PackedStringArray()
	for item in counts:
		lines.append(item if counts[item] == 1 else "%s  ×%d" % [item, counts[item]])
	_toast.text = "\n".join(lines)
	_toast.size = Vector2(440, 36 * lines.size() + 18)
	_toast.position = Vector2(740, 86)
	_toast.modulate.a = 1.0
	_toast.show()
	_fade = _toast.create_tween()
	_fade.tween_interval(3.0)
	_fade.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_fade.tween_callback(_toast.hide)

func drop_find(item: String, from: Vector2) -> void:
	var pickup := TextureButton.new()
	pickup.name = "DroppedTreasure"
	pickup.set_meta("find", item)
	pickup.texture_normal = COIN
	pickup.ignore_texture_size = true
	pickup.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	pickup.size = Vector2(46,46)
	pickup.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pickup.tooltip_text = "Collect the fox's find"
	pickup.z_index = 9
	get_parent().add_child(pickup)
	pickup.global_position = from - pickup.size / 2
	var fall := pickup.create_tween()
	fall.tween_property(pickup, "global_position:y", 956.0, 0.32).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	pickup.pressed.connect(func():
		pickup.queue_free()
		_notify(PackedStringArray([_grant(item)]))
		changed.emit()
	, CONNECT_ONE_SHOT)
	changed.emit()

func _process(delta: float) -> void:
	_time += delta
	_tail.visible = not away and fmod(_time, 10.0) < 7.1
	_tail.rotation = -0.28 + sin(_time * 2.5) * 0.045
	if get_viewport_rect().intersects(get_global_transform_with_canvas() * EFFECT_BOUNDS):
		_update_effects()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		_update_effects()

func _update_effects() -> void:
	var eyes := 0.0
	if not away and not _tail.visible:
		eyes = smoothstep(0.0, 0.25, absf(fmod(_time, 10.0) - 8.8))
	var decorated := lanterns > 0 or not stash.is_empty()
	if decorated or _had_decorations or eyes != _blink:
		queue_redraw()
	_had_decorations = decorated
	_blink = eyes

func _draw() -> void:
	if _blink > 0.0:
		for x in [-28, 12]:
			_glow(Vector2(x,-67), Color("#ffaa1c"), 19 * _blink)
			draw_circle(Vector2(x,-67), 6 * _blink, Color("#ffde65"), true, -1, true)
			draw_circle(Vector2(x-1,-67), 3 * _blink, INK, true, -1, true)
	for i in lanterns:
		var p: Vector2 = [Vector2(-102,-129),Vector2(92,-125),Vector2(-7,-169)][i]
		var tint: Color = LANTERNS[i]
		var length := 21.0 + sin(_time * 2 + i)
		draw_line(p, p + Vector2.DOWN * length, INK, 3)
		p.y += length
		_glow(p, tint, 29)
		draw_circle(p, 12, INK, true, -1, true)
		draw_circle(p, 9, tint, true, -1, true)
		draw_circle(p-Vector2(2,1), 5, Color("#fff9cd"), true, -1, true)
		for y in [-10,10]:
			draw_line(p+Vector2(-8,y), p+Vector2(8,y), INK, 5)
	if stash.is_empty():
		return
	for i in 5:
		var p := Vector2(114 + i*13, -52 + 19*sin(4*i + _time*1.4))
		var radius := 5.5 + 4.5*sin(_time*4 + 5*i)
		_glow(p, Color.GOLD, radius * 2.2)
		for axis in [Vector2.UP,Vector2.RIGHT]:
			draw_line(p - axis * radius, p + axis * radius, Color("#fffdd1"), 2.4, true)

func _glow(center: Vector2, tint: Color, radius: float) -> void:
	for i in range(1, 6):
		draw_circle(center, radius * i / 5.0, Color(tint, 0.12), true, -1, true)
