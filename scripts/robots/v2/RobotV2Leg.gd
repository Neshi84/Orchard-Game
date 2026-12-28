extends Node2D

## Grounded two-link leg. The boot pivots at its ankle pin, not the texture center.
const STRUT = preload("res://assets/robots/v2/strut.png")
const BOOT = preload("res://assets/robots/v2/boot.png")
const HUB = preload("res://assets/robots/v2/hip.png")
const LINK := 22.0
const ANKLE_HEIGHT := 9.0
const STRIDE := 48.0

var thigh: Sprite2D
var shin: Sprite2D
var foot: Sprite2D
var hip: Sprite2D


func _ready() -> void:
	thigh = _part(STRUT, Vector2(38, 48), 0.144)
	shin = _part(STRUT, Vector2(38, 48), 0.134)
	foot = _part(BOOT, Vector2(35, 83), ANKLE_HEIGHT / 87)
	hip = _part(HUB, Vector2(102, 103), 0.079)


func _part(texture: Texture2D, pivot: Vector2, ratio: float) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = texture
	part.centered = false
	part.offset = -pivot
	part.scale = Vector2.ONE * ratio
	add_child(part)
	return part


func step(mount: Vector2, phase: float, weight: float) -> void:
	# The planted half moves back one pixel per pixel of travel. The returning
	# foot clears the ground before it swings forward and levels for contact.
	var swing := maxf(0, phase * 2 - 1)
	var lift := sin(PI * swing)
	var advance := 0.25 - phase + smoothstep(0, 1, swing)
	foot.position = Vector2(STRIDE * advance * weight, -ANKLE_HEIGHT - 10 * lift * weight)
	foot.rotation = 0.17 * sin(TAU * swing) * weight
	hip.position = mount
	var span := foot.position - mount
	var bend := sqrt(maxf(0, LINK * LINK - 0.25 * span.length_squared()))
	var knee := mount + span * 0.5 + span.normalized().orthogonal() * bend
	_link(thigh, mount, knee)
	_link(shin, knee, foot.position)


func _link(part: Sprite2D, start: Vector2, end: Vector2) -> void:
	part.position = start
	part.rotation = (end - start).angle() - PI / 2
	part.scale.y = start.distance_to(end) / 221.0
