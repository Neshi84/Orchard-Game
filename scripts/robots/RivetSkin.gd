extends Node2D

## The head and boiler are painted at Rivet's original pivots. Only the
## accessories behind the shoulders need their own transforms.
const ATLAS = preload("res://assets/rivet_skins.png")
const ORIGINAL := "original"
const NAMES := {ORIGINAL: "Original", "bee": "Bee", "racer": "Racer", "mossy": "Mossy"}
const DOMES := {
	"bee": Rect2(85, 9, 419, 301),
	"racer": Rect2(558, 9, 417, 300),
	"mossy": Rect2(1028, 9, 420, 297),
}
const BOILERS := {
	"bee": Rect2(96, 323, 406, 366),
	"racer": Rect2(558, 323, 412, 367),
	"mossy": Rect2(1014, 323, 432, 366),
}
const DIALS := {"bee": Vector2(372, 497), "racer": Vector2(833, 497), "mossy": Vector2(1316, 497)}
const TANK := Rect2(-49, -107, 98, 86)
const WING := Rect2(139, 723, 320, 252)
const UPPER_SCALE := 0.19
const LOWER_SCALE := 0.14
const EXHAUST := Rect2(663, 696, 187, 318)
const IVY := Rect2(1120, 695, 213, 319)

var key: String
var boiler: Rect2
var dial: Vector2
var _upper: Sprite2D
var _lower: Sprite2D
var _ivy: Sprite2D


func _init(id: String) -> void:
	key = id
	show_behind_parent = true
	boiler = BOILERS[key]
	dial = TANK.position + (DIALS[key] - boiler.position) * TANK.size / boiler.size
	match key:
		"bee":
			_lower = _sprite(WING, Vector2(-32, -90), Vector2(310, 241), LOWER_SCALE)
			_upper = _sprite(WING, Vector2(-30, -91), Vector2(310, 241), UPPER_SCALE)
			_lower.modulate.a = 0.87
		"racer":
			_sprite(EXHAUST, Vector2(-49, -111), EXHAUST.size * 0.5, 0.18).rotation = -0.12
		"mossy":
			_ivy = _sprite(IVY, Vector2(-40, -96), Vector2(117, 15), 0.16)


func _sprite(region: Rect2, at: Vector2, pivot: Vector2, zoom: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ATLAS
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.region_filter_clip_enabled = true
	sprite.centered = false
	sprite.offset = -pivot
	sprite.position = at
	sprite.scale = Vector2.ONE * zoom
	add_child(sprite)
	return sprite


func pose(body: Vector2, clock: float, stride: float, tuck: float) -> void:
	position = body
	if _upper:
		var flutter := 0.065 * sin(TAU * clock) + 0.21 * stride * sin(5 * TAU * clock)
		# Spread both wings before the boots fold. The smaller wing trails the upstroke.
		var spread := smoothstep(0.0, 0.22, tuck)
		var beat := 9 * TAU * clock
		_upper.scale = Vector2.ONE * UPPER_SCALE * (1.0 + 0.20 * spread)
		_lower.scale = Vector2.ONE * LOWER_SCALE * (1.0 + 0.25 * spread)
		_upper.rotation = lerpf(0.17 + flutter, 0.21 + 0.47 * sin(beat), spread)
		_lower.rotation = lerpf(-0.83 - 0.65 * flutter, -0.61 + 0.36 * sin(beat - 0.55), spread)
	if _ivy:
		_ivy.rotation = 0.24 + (0.05 + 0.15 * stride) * sin(clock * 5)
