extends Node2D

signal started(duration: float, elapsed: float)

## One press cycle per request from Still. Children stay on the same marker until
## the claw (or a manual pickup) takes them. The station never credits stock.
const LOWER_END := 0.08 / 0.60
const RETRACT_AT := 0.50 / 0.60
const GAUGE := Vector2(440, 215)
const LAMP := Vector2(217, 526)
const PARK := -31.0

var motion: Tween
var _foot_y := 0.0
var _height := 0.0
var _pressure := 0.0
var _blocked := false
var _waiting := false

@onready var spawn: Marker2D = $BottleSpawnPoint
@onready var piston: Sprite2D = $Piston
@onready var stream: ColorRect = $PourStream
@onready var instruments: Node2D = $Housing/Instruments


func _ready() -> void:
	instruments.draw.connect(_draw_instruments)


func set_blocked(value: bool) -> void:
	_blocked = value
	instruments.queue_redraw()


func set_waiting(value: bool) -> void:
	_waiting = value
	instruments.queue_redraw()


func fill_bottle(scene: PackedScene, crate: Node2D, duration: float, elapsed: float) -> Area2D:
	var bottle = scene.instantiate()
	bottle.crate = crate
	spawn.add_child(bottle)
	_foot_y = -bottle.foot_offset()
	_height = bottle.sprite.get_rect().size.y * bottle.sprite.scale.y
	bottle.position.y = _foot_y
	var mouth_y := to_local(bottle.mouth.global_position).y
	stream.offset_bottom = mouth_y + 1.0
	bottle.sprite.material.set_shader_parameter("cork_seat", 0.0)
	var stroke := _stroke.bind(bottle, mouth_y)
	stroke.call(0.0)
	motion = create_tween()
	motion.tween_method(stroke, 0.0, 1.0, duration)
	started.emit(duration, elapsed)
	if elapsed > 0.0:
		motion.custom_step(minf(elapsed, duration - 0.001))
	await motion.finished
	motion = null
	instruments.queue_redraw()
	return bottle


func _stroke(t: float, bottle: Area2D, mouth_y: float) -> void:
	# An empty glass rises through the feed slot. Clip below the deck until seated.
	if t < LOWER_END or bottle.position.y != _foot_y:
		var rise := 1.0 - pow(1.0 - minf(t / LOWER_END, 1.0), 2.0)
		bottle.position.y = _foot_y + (1.0 - rise) * _height
		bottle.sprite.material.set_shader_parameter("feed_visible", rise)
	var fill := clampf((t - LOWER_END) / (RETRACT_AT - LOWER_END), 0.0, 1.0)
	bottle.set_fill_level(fill)
	var down := smoothstep(0.0, LOWER_END, t) - smoothstep(RETRACT_AT, 1.0, t)
	var target := lerpf(PARK, mouth_y - 8.0, down)
	if piston.position.y != target:
		piston.position.y = target
		stream.offset_top = target - 1.0
		queue_redraw()
	stream.visible = t >= LOWER_END and t < RETRACT_AT
	_pressure = down * (0.68 + 0.32 * sin(fill * PI))
	instruments.queue_redraw()


func _draw() -> void:
	# The narrow shaft slides behind the cap and the moving brass sleeve.
	draw_line(Vector2(0, -68), piston.position - Vector2(0, 8), Color("#401d0d"), 13)
	draw_line(Vector2(0, -68), piston.position - Vector2(0, 8), Color("#aaa6a0"), 10)
	draw_line(Vector2(-2, -68), piston.position - Vector2(2, 8), Color("#fff3d4"), 2)


func _draw_instruments() -> void:
	var tip := GAUGE + Vector2.from_angle(lerpf(2.5, 6.9, _pressure)) * 64.0
	instruments.draw_line(GAUGE, tip, Color("#57270e"), 14.0, true)
	instruments.draw_line(GAUGE, tip, Color("#ec4315"), 7.0, true)
	instruments.draw_circle(GAUGE, 15, Color("#582508"), true, -1, true)
	instruments.draw_circle(GAUGE, 9, Color("#ffbe45"), true, -1, true)
	if not motion and not _blocked and not _waiting:
		return
	var tint := Color("#a8ff25") if motion else Color("#61e5ea")
	if _blocked:
		tint = Color("#ff860c")
	instruments.draw_circle(LAMP, 66, Color(tint, 0.25), true, -1, true)
	instruments.draw_circle(LAMP, 37, tint, true, -1, true)
	instruments.draw_circle(LAMP - Vector2(9, 10), 17, Color("#fffdd7"), true, -1, true)
