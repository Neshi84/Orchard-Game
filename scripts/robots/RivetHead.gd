extends Node2D

## The shell uses the painted view from the sheet. The mechanisms animate on their own pivots.
const Pieces = preload("res://scripts/robots/DomeParts.gd")
const ATLAS = preload("res://assets/rivet.png")
const HEAD := Rect2(860, 48, 534, 418)
const COPPER = preload("res://assets/robot_dome.gdshader")
const INK := Color("#371408")

const DEFAULT := "classic"
const STYLES := {
	DEFAULT: "Classic", "clockwork": "Clockwork", "signal": "Signal",
	"tesla": "Tesla", "steam": "Twin stacks", "beacon": "Beacon", "vane": "Wind vane"
}
const Mechanism = preload("res://scripts/robots/DomeMechanism.gd")
# Room for the tips of the antennae, the glow and rising steam.
const BOUNDS := Rect2(-72, -96, 144, 144)

var _mechanism: Mechanism
var _base := Polygon2D.new()
var _copper := ShaderMaterial.new()
var _drawn_look := Vector2.INF
var _drawn_blink := -1.0
var _drawn_smile := false
var _drawn_nap := false
var style := DEFAULT:
	set(value):
		if value == style:
			return
		style = value if STYLES.has(value) else DEFAULT
		_set_shell()
		queue_redraw()
var phase := 0.0
var look := Vector2(0.9, -0.2)
var blink := 1.0
var happy := false
var asleep := false

func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_copper.shader = COPPER
	_base.material = _copper
	_base.texture = Pieces.SHEET
	_base.show_behind_parent = true
	_base.hide()
	add_child(_base)

func _set_shell() -> void:
	if _mechanism:
		_mechanism.free()
		_mechanism = null
	_base.visible = style != DEFAULT
	if not _base.visible:
		return
	var seat: Vector2 = Pieces.SEATS[style]
	_base.transform = Transform2D(0, Vector2.ONE * Pieces.SCALE, 0, Vector2(0,33) - seat * Pieces.SCALE)
	_base.polygon = Pieces.outlines[style]
	_base.uv = _base.polygon
	_copper.set_shader_parameter("left_eye", Pieces.EYES[style][0])
	_copper.set_shader_parameter("right_eye", Pieces.EYES[style][1])
	_mechanism = Mechanism.new(style)
	_mechanism.transform = _base.transform
	add_child(_mechanism)
	_pose(true)

func animate(delta: float, focus: Vector2, opening: float, smile: bool, nap: bool) -> void:
	phase += delta
	look = focus
	blink = opening
	happy = smile
	asleep = nap
	# Always advance the clock so returning to a robot restores its current pose.
	if is_visible_in_tree() and get_viewport_rect().intersects(get_global_transform_with_canvas() * BOUNDS):
		_pose()

func _pose(force := false) -> void:
	# Subpixel gaze changes from the idle bob don't need new eye geometry.
	var moved := force or _drawn_look.distance_squared_to(look) >= 0.0001
	var expression := force or _drawn_blink != blink or _drawn_smile != happy or _drawn_nap != asleep
	if style == DEFAULT:
		if moved or expression:
			queue_redraw()
	else:
		_mechanism.pose.call(phase)
		if moved:
			var shift := Vector2((look.x - 0.9) * 3.5, (look.y - 0.46) * 5)
			_copper.set_shader_parameter("focus", shift)
		if expression:
			_copper.set_shader_parameter("smiling", happy)
			_copper.set_shader_parameter("opening", 0.0 if asleep or happy else blink)
	if moved:
		_drawn_look = look
	_drawn_blink = blink
	_drawn_smile = happy
	_drawn_nap = asleep

func _draw() -> void:
	if style != DEFAULT:
		return
	draw_texture_rect_region(ATLAS, Rect2(-44,-34.5,88,69), HEAD)
	for eye in [Vector2(-1.6,6),Vector2(24,6)]:
		draw_set_transform(eye, 0, Vector2(0.88, blink))
		if asleep:
			draw_set_transform(eye)
			draw_arc(Vector2(0, -3), 5.8, 0.38, PI - 0.38, 12, INK, 2.9, true)
		elif happy:
			draw_arc(Vector2(0, 2), 5.4, PI, TAU, 14, INK, 3.6, true)
		else:
			draw_circle(Vector2.ZERO, 8.6, Color("#fff5d8"), true, -1, true)
			draw_circle(look * 3.4, 5.2, INK, true, -1, true)
			draw_circle(look * 3.4 + Vector2(-1.4, -2.2), 1.25, Color.WHITE, true, -1, true)
	draw_set_transform(Vector2(11,12), 0, Vector2(0.96,1))
	draw_arc(Vector2.ZERO, 6.4, 0.38, PI - 0.38, 16, INK, 3.3, true)
