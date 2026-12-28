extends Node2D

## The arm is in chassis pixels. Rotate the painted links about their pins.
## The brass sleeve stays rigid even at the farthest canopy target.
const LINK := 28.0
@export var bend := 1.0
@onready var shoulder: Node2D = $Shoulder
@onready var elbow: Node2D = $Shoulder/Elbow
@onready var wrist: Node2D = $Shoulder/Elbow/Wrist
@onready var tool: Marker2D = $Shoulder/Elbow/Wrist/ToolMount
@onready var contact: Marker2D = $Shoulder/Elbow/Wrist/ToolMount/Contact
@onready var lower: Sprite2D = $Shoulder/Elbow/Wrist/ToolMount/BottomJaw


func reach(point: Vector2, angle: float, closure: float, size := 1.0) -> void:
	tool.scale = Vector2.ONE * size
	var pin := point - position - Vector2.from_angle(angle) * contact.position.x * size
	# Equal rigid links fold about the elbow. Only the steel piston telescopes.
	var fold := acos(clampf(pin.length() / (2.0 * LINK), 0.0, 1.0))
	shoulder.rotation = pin.angle() + bend * fold
	elbow.rotation = -2.0 * bend * fold
	var length := maxf(LINK, pin.length() - LINK)
	wrist.position.x = length
	$Shoulder/Elbow/Shaft.scale.x = (length - 14.0) / 20.0
	wrist.rotation = angle - shoulder.rotation - elbow.rotation
	var spread := lerpf(1.34, 0.78, closure)
	tool.get_node("TopJaw").rotation = -spread
	lower.rotation = spread
	# Keep the apple between the fingers once the gripper reaches it.
	lower.z_index = 1 if size > 1.1 else 0
