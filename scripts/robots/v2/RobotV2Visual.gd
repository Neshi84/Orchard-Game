extends Node2D

## Pure visual rig. The playground supplies clips. Live helpers supply the same
## pose channels from Rivet's existing action clock and actual fruit positions.
const Arm = preload("res://scripts/robots/v2/RobotV2Arm.gd")
const Drive = preload("res://scripts/robots/v2/RobotV2Drive.gd")
const Shell = preload("res://scripts/robots/v2/RobotV2Shell.gd")
const CLIPS := [&"idle", &"move", &"harvest", &"carry", &"unload"]
const WHEEL_RADIUS := Drive.AXLE_HEIGHT
const REST := Vector2(58, -31)
const FRUIT_OFFSET := Vector2(0, 6)

# Keyed in motion.tres. All contact positions are relative to the ground pivot.
var hand := REST
var grip := 0.22
var blink := 1.0
var wave := 0.0
var bob := Vector2.ZERO

@onready var player: AnimationPlayer = $AnimationPlayer
@onready var chassis: Shell = $Chassis
@onready var drive: Drive = $DriveAssembly
@onready var wheel: Sprite2D = $DriveAssembly/Wheel
@onready var head: Marker2D = $Chassis/HeadMount
@onready var antenna: Marker2D = $Chassis/HeadMount/CosmeticMount
@onready var cargo: Marker2D = $Chassis/CargoMount
@onready var near_arm: Arm = $Chassis/NearArm
@onready var far_arm: Arm = $Chassis/FarArm
@onready var fruit: Sprite2D = $Fruit
@onready var rim: Sprite2D = $Rim


func _ready() -> void:
	process_priority = 2
	play_clip(&"idle")


func play_clip(clip: StringName) -> void:
	# A clip only keys the channels it uses. Clear the previous pose first.
	player.play(&"RESET")
	player.advance(0)
	player.play(clip)
	player.seek(0, true)
	_sample_clip()


func _process(_delta: float) -> void:
	_sample_clip()


func _sample_clip() -> void:
	var clip := player.assigned_animation
	var t := player.current_animation_position
	var loaded := clip == &"carry" or clip == &"unload"
	var taking := clip == &"harvest"
	var moving := clip == &"move" or clip == &"carry"
	var distance := drive.preview_distance(wheel.rotation / TAU, loaded)
	set_motion(bob, distance, 1.0 if moving else 0.0, t)
	var looking := hand if taking or loaded else Vector2(120, -120 + 34 * wave)
	var point := hand + (drive.lift if not taking and not loaded else Vector2.ZERO)
	var size := 1.0
	if taking:
		size += 0.6 * smoothstep(0.2, 0.8, t) * (1.0 - smoothstep(1.95, 2.4, t))
	if cargo.visible:
		var support := 1.0
		if clip == &"unload":
			support = 1.0 - smoothstep(0, 0.32, t) + smoothstep(2.28, 2.6, t)
		elif taking:
			support = 1.0 - smoothstep(0, 0.3, t) + smoothstep(2.31, 2.7, t)
		point = point.lerp(chassis.transform * (cargo.transform * Vector2(26, -16)), support)
	pose(point, looking, t, size)
	_preview_fruit(clip, t)


func set_motion(offset: Vector2, distance: float, weight: float, clock: float) -> void:
	chassis.position = offset + drive.lift
	drive.pose(chassis.position, distance, weight)
	chassis.animate(clock, weight)


func pose(point: Vector2, look: Vector2, clock: float, jaw_size := 1.0) -> void:
	var local_point := point - chassis.position
	var angle := (local_point - far_arm.position).angle()
	far_arm.reach(local_point, angle, grip * (0.68 if jaw_size > 1.1 else 1.0), jaw_size)
	if cargo.visible:
		var handle: Vector2 = cargo.transform * $Chassis/CargoMount/Handle.position
		var angle_to_handle := 1.96 if cargo.position.x < 0 else 0.24 + cargo.rotation * 0.48
		near_arm.reach(handle, angle_to_handle, 0.91)
	else:
		var rest := Vector2(-44 + 9 * wave, -29 - 5 * absf(wave))
		near_arm.reach(rest, 1.23 - 0.32 * wave, 0.38)
	rim.visible = cargo.visible
	rim.transform = chassis.transform * cargo.transform * $Chassis/CargoMount/Basket.transform
	var eyes := $Chassis/HeadMount/Eyes
	var gaze := (look - (chassis.transform * head.position)).normalized()
	eyes.position = Shell.EYE_CENTER + gaze * 0.82
	eyes.scale.y = blink
	eyes.get_node("Near/Glow").modulate.a = 0.82 + 0.18 * sin(clock * 4.0)
	eyes.get_node("Far/Glow").modulate.a = 0.82 + 0.18 * sin(clock * 4.0)
	antenna.get_node("Lamp").modulate.a = 0.65 + 0.35 * sin(clock * 5.0)


func _preview_fruit(clip: StringName, t: float) -> void:
	# Demonstration apples are sprites only. This scene owns no inventory.
	var loaded := clip == &"carry" or clip == &"unload"
	$Chassis/CargoMount/Contents.visible = clip == &"carry"
	fruit.visible = loaded or clip == &"harvest"
	fruit.rotation = 0
	fruit.modulate.a = 1.0
	var in_basket := chassis.transform * (cargo.transform * Vector2(9, -18))
	if clip == &"harvest":
		if t < 1.09:
			fruit.position = Vector2(108, -163) - FRUIT_OFFSET
			fruit.modulate.a = smoothstep(0, 0.16, t)
		elif t < 1.97:
			fruit.position = hand - FRUIT_OFFSET
		else:
			var drop := clampf((t - 1.97) / 0.3, 0, 1)
			var landing := in_basket if cargo.visible else Vector2(99, -15)
			fruit.position = Vector2(55, -115).lerp(landing, drop * drop)
			fruit.modulate.a = 1.0 - smoothstep(2.44, 2.7, t)
	elif loaded:
		fruit.position = in_basket if cargo.visible else hand - FRUIT_OFFSET
		if clip == &"unload" and t > 1.03:
			var drop := clampf((t - 1.03) / 0.58, 0, 1)
			var release := Vector2(84, -55) + drive.lift if cargo.visible else Vector2(68, -110)
			fruit.position = Vector2(lerpf(release.x, 131, drop), lerpf(release.y, -16, drop * drop))
			var bounce := clampf((t - 1.61) / 0.34, 0, 1)
			fruit.position += Vector2(9 * bounce, -10 * sin(PI * bounce))
			fruit.rotation = drop * 1.25 + bounce * 0.33
			fruit.modulate.a = 1.0 - smoothstep(2.25, 2.56, t)
