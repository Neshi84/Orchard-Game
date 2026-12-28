extends Node2D

## The shell uses the painted view from the sheet. The mechanisms animate on their own pivots.
const Pieces = preload("res://scripts/robots/DomeParts.gd")
const RivetSkin = preload("res://scripts/robots/RivetSkin.gd")
const ATLAS = preload("res://assets/rivet.png")
const HEAD := Rect2(860, 48, 534, 418)
const GOGGLES = preload("res://assets/rivet_goggles.svg")
const CLASSIC_FRAME := Rect2(-18, -14.5, 54, 30.5)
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
var _feelers: Array[Node2D] = []
var _face_offset := Vector2.ZERO
var _goggles := Sprite2D.new()
var _copper := ShaderMaterial.new()
var _drawn_look := Vector2.INF
var _drawn_blink := -1.0
var _drawn_smile := false
var _drawn_nap := false
var skin_id := RivetSkin.ORIGINAL:
	set(value):
		if skin_id == value or not RivetSkin.NAMES.has(value):
			return
		skin_id = value
		# The honey and checkered bands sit higher than the plain rolled rim.
		_face_offset = Vector2(0, -3.5) if skin_id in ["bee", "racer"] else Vector2.ZERO
		for feeler in _feelers:
			feeler.free()
		_feelers.clear()
		if skin_id == "bee":
			for anchor in [Vector2(-23, -12), Vector2(19, -15)]:
				var stalk := Node2D.new()
				stalk.position = anchor
				stalk.draw.connect(_draw_feeler.bind(stalk))
				add_child(stalk)
				move_child(stalk, 0)
				_feelers.append(stalk)
		_set_shell()
		queue_redraw()
var style := DEFAULT:
	set(value):
		if value == style:
			return
		style = value if STYLES.has(value) else DEFAULT
		_set_shell()
		queue_redraw()
var phase := 0.0
var look := Vector2(0.9, 0.46)
var blink := 1.0
var happy := false
var asleep := false

func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_copper.shader = COPPER
	_goggles.material = _copper
	_goggles.texture = GOGGLES
	add_child(_goggles)
	_set_shell()

func _set_shell() -> void:
	if _mechanism:
		_mechanism.free()
		_mechanism = null
	var frame := CLASSIC_FRAME
	if skin_id != RivetSkin.ORIGINAL:
		frame = Rect2(-17, -13, 52, 29)
		frame.position += _face_offset
	elif style != DEFAULT:
		var seat: Vector2 = Pieces.SEATS[style]
		var origin := Vector2(0, 33) - seat * Pieces.SCALE
		_mechanism = Mechanism.new(style)
		_mechanism.transform = Transform2D(0, Vector2.ONE * Pieces.SCALE, 0, origin)
		add_child(_mechanism)
		move_child(_mechanism, 0)
		frame = _mechanism.transform * Pieces.GOGGLES[style]
	_goggles.position = frame.get_center()
	_goggles.rotation = Pieces.FRAME_TILT if _mechanism else 0.0
	_goggles.scale = frame.size / GOGGLES.get_size()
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
	# Subpixel gaze changes from the idle bob don't need new shader parameters.
	var moved := force or _drawn_look.distance_squared_to(look) >= 0.0001
	var expression := force or _drawn_blink != blink or _drawn_smile != happy or _drawn_nap != asleep
	if _mechanism:
		_mechanism.pose.call(phase)
	if not _feelers.is_empty():
		_feelers[0].rotation = -0.35 + 0.10 * sin(phase * 5.0)
		_feelers[1].rotation = 0.35 + 0.10 * sin(phase * 5.0 + 0.8)
	if moved:
		_copper.set_shader_parameter("focus", look)
		_drawn_look = look
	if expression:
		_copper.set_shader_parameter("smiling", happy)
		_copper.set_shader_parameter("opening", 0.0 if asleep or happy else blink)
	_drawn_blink = blink
	_drawn_smile = happy
	_drawn_nap = asleep

func _draw_feeler(stalk: Node2D) -> void:
	var tip := Vector2(0, -26)
	stalk.draw_line(Vector2.ZERO, tip, INK, 4.0, true)
	stalk.draw_line(Vector2.ZERO, tip, Color("#935426"), 1.5, true)
	for center in [Vector2.ZERO, tip]:
		var radius := 5.5 if center == tip else 3.6
		stalk.draw_circle(center, radius, INK, true, -1, true)
		stalk.draw_circle(center, radius - 1.5, Color("#e79019"), true, -1, true)
		stalk.draw_circle(center + Vector2(-0.6, -0.8), radius * 0.51, Color("#ffdf43"), true, -1, true)
	stalk.draw_circle(tip + Vector2(-1, -1.5), 1.5, Color("#fffad1"), true, -1, true)

func _draw() -> void:
	if _mechanism:
		Pieces.draw(self, style, _mechanism.transform)
		return
	var bounds := Rect2(-44, -34.5, 88, 69)
	if skin_id == RivetSkin.ORIGINAL:
		draw_texture_rect_region(ATLAS, bounds, HEAD)
	else:
		draw_texture_rect_region(RivetSkin.ATLAS, bounds, RivetSkin.DOMES[skin_id])
	draw_arc(Vector2(11.8, 13.3) + _face_offset, 5.35, 0.42, PI - 0.42, 16, INK, 2.75, true)
