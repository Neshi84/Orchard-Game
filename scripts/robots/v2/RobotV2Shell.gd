extends Node2D

## Replace just the painted shell. All styles keep the same animated eye,
## shoulder, cargo and antenna mounts.
const OPTIONS := [&"brass", &"bee", &"racer", &"mossy"]
const BODIES := {
	&"brass": preload("res://assets/robots/v2/body.png"),
	&"bee": preload("res://assets/robots/v2/bee_body.png"),
	&"racer": preload("res://assets/robots/v2/racer_body.png"),
	&"mossy": preload("res://assets/robots/v2/mossy_body.png"),
}
const DOMES := {
	&"brass": preload("res://assets/robots/v2/dome.png"),
	&"bee": preload("res://assets/robots/v2/bee_dome.png"),
	&"racer": preload("res://assets/robots/v2/racer_dome.png"),
	&"mossy": preload("res://assets/robots/v2/mossy_dome.png"),
}
const SOCKETS := {
	&"bee": Vector2(161, 149),
	&"racer": Vector2(161, 150),
	&"mossy": Vector2(165, 195),
}
const EYE_CENTER := Vector2(2.6, -17.5)

var style := &"brass"
@onready var body: Sprite2D = $Body
@onready var dome: Sprite2D = $HeadMount/Dome
@onready var _brass_body := body.transform
@onready var _brass_dome := dome.transform
@onready var eyes: Node2D = $HeadMount/Eyes
@onready var antenna: Marker2D = $HeadMount/CosmeticMount
@onready var feeler: Marker2D = antenna.duplicate()


func _ready() -> void:
	feeler.name = "SecondFeeler"
	feeler.hide()
	$HeadMount.add_child(feeler)


func select(key: StringName) -> void:
	if key == style or key not in OPTIONS:
		return
	style = key
	body.texture = BODIES[key]
	body.self_modulate = Color.WHITE
	dome.texture = DOMES[key]
	if key == &"brass":
		body.transform = _brass_body
		dome.transform = _brass_dome
	else:
		body.scale = Vector2(86, 96) / body.texture.get_size()
		dome.scale = Vector2.ONE * 0.294
		# Register each part by its near socket. The moss extends above the cap.
		var socket: Vector2 = SOCKETS[key]
		dome.position = EYE_CENTER - (socket - dome.texture.get_size() * 0.5) * dome.scale
	$Wings.visible = key == &"bee"
	$Exhaust.visible = key == &"racer"
	$Ivy.visible = key == &"mossy"
	eyes.modulate = Color(0.81, 1.17, 0.78) if key == &"mossy" else Color.WHITE
	$NearArm.modulate = Color("#c1d19d") if key == &"mossy" else Color.WHITE


func animate(clock: float, travel_weight: float) -> void:
	feeler.visible = style == &"bee" and antenna.visible
	if feeler.visible:
		feeler.position = Vector2(13, antenna.position.y - 4)
		feeler.scale = antenna.scale
		feeler.rotation = 0.47 + 0.68 * antenna.rotation
		feeler.get_node("Lamp").modulate.a = antenna.get_node("Lamp").modulate.a
	if style == &"bee":
		var flap := 0.045 * sin(TAU * clock) + travel_weight * 0.19 * sin(5 * TAU * clock)
		$Wings/Upper.rotation = 0.14 + flap
		$Wings/Lower.rotation = -0.79 - flap * 0.67
	elif style == &"mossy":
		$Ivy.rotation = 0.13 + (0.04 + 0.12 * travel_weight) * sin(TAU * clock * 2.5)
