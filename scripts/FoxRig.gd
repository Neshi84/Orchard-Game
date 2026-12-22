extends Node2D

## Local origin is the floor under the spine. Facing mirrors the whole rig.
const MeshBuilder = preload("res://scripts/AnimalAnimationMesh.gd")
const ATLAS = preload("res://assets/fox_rig.png")
const MOTION = preload("res://assets/fox_animation.gdshader")
const REGIONS := [
	Rect2(38, 38, 454, 421), Rect2(1025, 96, 504, 346),
	Rect2(637, 525, 231, 464), Rect2(1121, 583, 285, 404)
]
const TORSO := Rect2(503, 131, 501, 309)
const THIGH := Rect2(98, 544, 340, 435)
const HEAD_SCALE := 0.113
const REST_MOUTH := Vector2(55, -31)
const FAR_TINT := Color(0.76, 0.64, 0.61)
static var _meshes: Dictionary = {}

var phase := 0.0
var weight := 0.0
var sneak := 0.0
var crouch := 0.0
var wiggle := 0.0
var dig := 0.0
var scratch_phase := 0.0
var leap := 0.0
var pitch := 0.0
var landing := 0.0
var sniff := 0.0
var reach := Vector2.ZERO
var alarm := 0.0
var tuck := 0.0
var mouth := REST_MOUTH
var _time := 0.0
var _tail_angle := 0.0
var _head: MeshInstance2D
var _tail: MeshInstance2D
var _torso: Sprite2D
var _arms: Array[MeshInstance2D] = []
var _shins: Array[MeshInstance2D] = []
var _thighs: Array[Sprite2D] = []

func _ready() -> void:
	_tail = _mesh(1, 0.119)
	_make_legs(true)
	_torso = _sprite(TORSO)
	_make_legs(false)
	_head = _mesh(0, HEAD_SCALE)
	pose(0.0)

func _sprite(region: Rect2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ATLAS
	sprite.region_enabled = true
	sprite.region_rect = region
	add_child(sprite)
	return sprite

func _mesh(piece: int, factor: float) -> MeshInstance2D:
	var region: Rect2 = REGIONS[piece]
	if not _meshes.has(piece):
		_meshes[piece] = MeshBuilder.build(region.size * factor)
	var layer := MeshInstance2D.new()
	layer.mesh = _meshes[piece]
	layer.texture = ATLAS
	var material := ShaderMaterial.new()
	material.shader = MOTION
	material.set_shader_parameter("piece", piece)
	material.set_shader_parameter("region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
	layer.material = material
	add_child(layer)
	return layer

func _make_legs(far_side: bool) -> void:
	var shin := _mesh(3, 0.08)
	var thigh := _sprite(THIGH)
	thigh.offset = THIGH.get_center() - Vector2(268, 704)
	var arm := _mesh(2, 0.087)
	if far_side:
		for piece in [arm, thigh, shin]:
			piece.self_modulate = FAR_TINT
	_shins.append(shin)
	_thighs.append(thigh)
	_arms.append(arm)

func advance(distance: float, stride_weight: float, slow: bool) -> void:
	var stride := 64.0 if slow else 142.0
	phase = fposmod(phase + distance / stride, 1.0)
	weight = stride_weight
	sneak = 1.0 if slow else 0.0

# The contact section travels backwards as fast as the fox moves forward.
# In recovery the paw folds up, passes under the shoulder, then reaches.
func _paw(front: bool, far_side: bool) -> Vector2:
	var side := 1.0 if far_side else -1.0
	var base := Vector2((20 if front else -15) + side * 4.5, -5.0 if front else -4.0)
	var offset := 0.0 if front else 0.5
	if far_side:
		offset -= lerpf(0.10, 0.5, sneak)
	var t := fposmod(phase + offset, 1.0)
	var contact := lerpf(0.19, 0.43, sneak)
	var swing := maxf(0, (t - contact) / (1.0 - contact))
	var x := 13.5 * (1.0 - 2.0 * t / contact)
	if t > contact:
		x = -13.5 * cos(swing * PI) - 6.0 * sin(swing * TAU)
	var lift := sin(PI * swing)
	var foot := base + weight * Vector2(x, -lift * lerpf(15.0, 7.0, sneak))
	foot += Vector2(27.0 if front else -24.0, -9 + side * 3) * leap
	if front:
		# Pull through the soil, then lift the paw on its way forward.
		var scrape := TAU * scratch_phase + (PI if far_side else 0.0)
		foot += Vector2(16 + 14 * cos(scrape), -9 * maxf(0, -sin(scrape))) * dig
		foot.x += 5.0 * (crouch + landing)
	else:
		foot.x -= 4.0 * landing
	foot.x *= 1.0 - tuck * 0.44
	return foot

func _leg(front: bool, side: int, anchor: Vector2) -> void:
	var foot := _paw(front, side == 0)
	var delta := foot - anchor
	var axis := delta.normalized()
	var length := 13.6 if front else 17.0
	# Two equal links. The forelegs fold back, the hind knees point forward.
	var bend := sqrt(maxf(1.0, length * length - delta.length_squared() * 0.25))
	var joint := delta * 0.5 + Vector2(axis.y, -axis.x) * bend * (-1 if front else 1)
	var leg := _arms[side] if front else _shins[side]
	leg.position = anchor
	leg.material.set_shader_parameter("knee", joint)
	leg.material.set_shader_parameter("wrist", delta)
	var curl := clampf((-foot.y - 5) / 14, 0, 1)
	leg.material.set_shader_parameter("toe_angle", curl * (0.8 if front else 1.1) - (1.1 if front else -0.55) * leap)
	if not front:
		var thigh := _thighs[side]
		thigh.position = anchor
		thigh.rotation = joint.angle() - Vector2(-95, 214).angle()
		thigh.scale = Vector2.ONE * clampf(joint.length() / 234.0, 0.073, 0.091)

func pose(delta: float) -> void:
	_time += delta
	scratch_phase = scratch_phase + delta * 3.0 if dig > 0.0 else 0.0
	var run := weight * (1.0 - sneak)
	var cycle := phase * TAU
	var spring := cos(cycle * 2.0 - 1.5) * 2.6 * run
	var roll := cos(cycle - 0.9) * 3.3 * run
	var breath := sin(_time * 3.6) * 0.65 * (1.0 - weight)
	var dip := 5.0 * landing + 3.0 * sneak * weight + 6.0 * tuck
	var hip := Vector2(-13 + wiggle * 1.8, -29 + dip + spring - roll + wiggle * 2 + crouch * 2)
	var shoulder := Vector2(19, -30 + dip + spring + roll + 9 * crouch + breath)
	hip += Vector2(-4, 5 * pitch) * leap
	shoulder += Vector2(5, -5 * pitch) * leap
	shoulder.y += dig * (1.5 + 1.6 * sin(scratch_phase * TAU)) - 4 * alarm
	hip.y += tuck * 6
	_torso.position = hip.lerp(shoulder, 0.5) + Vector2(1, -1.5)
	_torso.rotation = (shoulder - hip).angle()
	_torso.scale = Vector2(0.122 + 0.017 * leap - 0.012 * tuck, 0.117 - 0.015 * leap)
	for side in 2:
		_leg(false, side, hip)
		_leg(true, side, shoulder)
	var follow := 0.06 + 0.21 * sin(_time * 2.9) + run * (0.20 + sin(cycle - 1.5) * 0.16)
	follow += 0.45 * leap * pitch + 0.22 * wiggle + 0.58 * dig + 0.72 * alarm - 0.3 * tuck
	_tail_angle = lerpf(_tail_angle, follow, 1.0 - exp(-14 * delta))
	_tail.rotation = _tail_angle
	_tail.position = hip + Vector2(-5, -2) + Vector2(-25, 0).rotated(_tail_angle)
	_tail.material.set_shader_parameter("clock", _time)
	_tail.material.set_shader_parameter("wind", run)
	var bob := 0.5 * sin(_time * 3.4) - roll * 0.62
	_head.position = shoulder + Vector2(20.5, -15.0 + bob) + reach
	_head.position += Vector2(2, 8) * crouch + Vector2(6, 6) * sniff
	_head.position += Vector2(-6, -3) * alarm + Vector2(-9, 4) * tuck
	_head.rotation = 0.27 * crouch + 0.22 * sniff - 0.17 * pitch * leap - 0.15 * alarm
	_head.rotation += 0.065 * sin(scratch_phase * TAU) * dig + 0.04 * sin(cycle) * run
	var blink := 1.0 - smoothstep(0.012, 0.085, absf(fmod(_time + 0.6, 2.87) - 1.6))
	var flick := pow(maxf(0.0, cos(_time * 5.7)), 11.0) * (1.0 - run)
	_head.material.set_shader_parameter("blink", blink)
	_head.material.set_shader_parameter("flick", flick)
	_head.material.set_shader_parameter("wind", run + leap)
	mouth = _head.position + Vector2(14.6, 14.0).rotated(_head.rotation)
