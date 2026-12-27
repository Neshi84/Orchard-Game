extends Button

var _motion: Tween

func _init(caption: String) -> void:
	text = caption
	custom_minimum_size = Vector2(242,74)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	add_theme_font_size_override("font_size", 31)
	var fills := {"normal":"#713813", "hover":"#984714", "pressed":"#49210f", "disabled":"#887560"}
	for mode in fills:
		var wood := StyleBoxFlat.new()
		wood.bg_color = Color(fills[mode])
		wood.set_corner_radius_all(15)
		wood.set_border_width_all(3)
		wood.border_color = Color("#ffbb53") if mode != "disabled" else Color("#bca586")
		wood.shadow_size = 3
		wood.shadow_color = Color("#512515")
		wood.shadow_offset.y = 1 if mode == "pressed" else 4
		add_theme_stylebox_override(mode, wood)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color("#fff9b8")
	ring.set_corner_radius_all(15)
	ring.set_border_width_all(5)
	add_theme_stylebox_override("focus", ring)
	add_theme_color_override("font_disabled_color", Color("#dfd2bd"))
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))

func _hover(active: bool) -> void:
	if disabled:
		return
	if _motion:
		_motion.kill()
	pivot_offset = size / 2
	_motion = create_tween()
	_motion.tween_property(self, "scale", Vector2.ONE * (1.035 if active else 1.0), 0.12)
