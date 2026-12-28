extends Node2D

const DIP := 0.23
const BEAK_ANGLE := 0.14
const EXTENDED := Vector2(1.62, 1.12)
const PERCH_BOUNDS := Rect2(-140, -135, 280, 270)

var flying := false
var bank := 0.0
var reach := 0.0
var level := 0.0
var _time := 0.0
var _wing_speed := 0.0
var _blink_in := 2.0
var _had_glints := false

@onready var rig: Node2D = $Facing/Rig
@onready var near_wing: Sprite2D = $Facing/Rig/NearWing
@onready var far_wing: Sprite2D = $Facing/Rig/FarWing
@onready var tail: Sprite2D = $Facing/Rig/Tail
@onready var beak: Sprite2D = $Facing/Rig/Beak
@onready var tip: Marker2D = $Facing/Rig/Beak/Tip
@onready var glass: ShaderMaterial = $Facing/Rig/Body.material

func face(direction: float) -> void:
	$Facing.transform = Transform2D(Vector2(direction, 0), Vector2.DOWN, Vector2.ZERO)

## Both the pickup and delivery poses face right. Position the body from the
## extended beak's actual pivot so the tip comes to rest on the target.
func contact_offset() -> Vector2:
	var extended_tip := beak.position + (tip.position * EXTENDED).rotated(BEAK_ANGLE)
	return (extended_tip * rig.scale).rotated(DIP)

func _process(delta: float) -> void:
	_time += delta
	_blink_in -= delta
	if _blink_in < -0.16:
		_blink_in = randf_range(2.2, 4.5)
	_wing_speed = move_toward(_wing_speed, 1.0 if flying else 0.0, delta * 5.5)
	# Keep flight and contact poses live. Only skip the settled perch.
	if _wing_speed == 0.0 and reach == 0.0 and not _had_glints:
		if not get_viewport_rect().intersects(get_global_transform_with_canvas() * PERCH_BOUNDS):
			return
	_pose()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		_pose()

func _pose() -> void:
	var blink := clampf(1.0 - absf(_blink_in + 0.08) / 0.08, 0.0, 1.0)
	var beat := _time * TAU * 6.3
	var bob := sin(_time * 5.4)
	near_wing.rotation = lerpf(-1.13, -0.22 + 0.79 * sin(beat), _wing_speed)
	far_wing.rotation = lerpf(-0.68, -0.52 + 0.69 * sin(beat - 0.85), _wing_speed)
	tail.rotation = lerpf(0.69, 0.18 + 0.16 * bob - bank, _wing_speed)
	# Lean forward on the perch so the folded wings clear the ports.
	rig.position.x = 11.0 * (1.0 - _wing_speed)
	rig.position.y = -4.0 * bob * _wing_speed * (1.0 - reach)
	rig.rotation = lerpf(0.038 * sin(2.8 * _time) + bank, DIP, reach)
	beak.rotation = lerpf(-0.15 + 0.045 * bob, BEAK_ANGLE, reach)
	beak.scale = Vector2(0.89, 1.0).lerp(EXTENDED, reach)
	glass.set_shader_parameter("blink", blink)
	glass.set_shader_parameter("tilt", rig.rotation)
	glass.set_shader_parameter("fill", level)
	if reach >= 0.8 or _had_glints:
		queue_redraw()
	_had_glints = reach >= 0.8

func _draw() -> void:
	# A few glints around the point of contact, clear of the fruit label.
	if reach < 0.8:
		return
	var point := to_local(tip.global_position)
	for i in 3:
		var center := point + Vector2(6 + 8 * i, -16 - 6 * (i % 2))
		var size := (reach - 0.8) * (14.0 + 9.0 * sin(_time * 12.0 + i * 2.0))
		draw_line(center - Vector2.UP * size, center + Vector2.UP * size, Color.GOLD, 1.8, true)
		draw_line(center - Vector2.RIGHT * size, center + Vector2.RIGHT * size, Color.LIGHT_YELLOW, 1.6, true)
