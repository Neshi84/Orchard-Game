extends Node2D

## Only created on the first live helper in a debug run with --robot-v2.
## Rivet continues to own all targeting, animations, signals and fruit nodes.
const Visual = preload("res://scenes/robots/v2/RobotV2Visual.tscn")
const Rig = preload("res://scripts/robots/v2/RobotV2Visual.gd")
const Artwork = preload("res://scripts/RivetArtwork.gd")

var rig: Rig = Visual.instantiate()
var _last_x: float
var _drive := &"wheel"
@onready var robot := get_parent() as Node2D
@onready var art: Artwork = robot.artwork


func _ready() -> void:
	name = "RobotV2Adapter"
	_last_x = robot.position.x
	add_child(rig)
	rig.player.stop()
	rig.set_process(false)
	# Keep the tip below the existing task badge without changing hit areas.
	rig.antenna.scale = Vector2.ONE * 0.65
	rig.antenna.position.y = -42
	rig.cargo.get_node("Handle").position.x = 26
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--robot-v2-style="):
			rig.chassis.select(StringName(arg.trim_prefix("--robot-v2-style=")))
		elif arg.begins_with("--robot-v2-drive="):
			var key := StringName(arg.trim_prefix("--robot-v2-drive="))
			if key in Rig.Drive.OPTIONS:
				_drive = key
	_sync()


func _exit_tree() -> void:
	if is_instance_valid(art):
		art.show()


func _process(_delta: float) -> void:
	_sync()


func _sync() -> void:
	# Read the mounted tools, never the requested loadout. A swap is pending
	# until the current reach or carry has finished on the original rig.
	var travel := robot.position.x - _last_x
	_last_x = robot.position.x
	var unsupported := art.vacuum.visible or art.shaker or art.engine.visible or art.wheels
	visible = not unsupported and not art.skin and art.head.style == art.head.DEFAULT
	art.visible = not visible
	if not visible:
		return
	transform = art.transform
	rig.drive.select(&"tracks" if art.tracks.visible else _drive)
	rig.wheel.rotation += travel * transform.x.x / Rig.WHEEL_RADIUS
	rig.head.rotation = art.head.rotation
	rig.blink = art.head.blink
	rig.antenna.rotation = -0.19 + 0.09 * sin(art._time * 3.8) - 0.2 * art._stride
	rig.wave = sin(art._phase) * art._stride + art._wave
	rig.set_motion(art._body, rig.wheel.rotation * Rig.WHEEL_RADIUS, art._stride, art._time)
	rig.cargo.visible = art.has_bucket
	# Rivet tosses into the off-hand bucket. Keep the rim at that same spot.
	rig.cargo.position = art._basket - rig.chassis.position
	if rig.chassis.style == &"brass":
		var paint: Color = art.material.get_shader_parameter("enamel")
		rig.chassis.body.self_modulate = Color.WHITE.lerp(paint, 0.55 * paint.a)
	var carried: Sprite2D
	var point: Vector2 = Rig.REST + rig.drive.lift + Vector2(-6 * rig.wave, 2 * rig.wave)
	var size := 1.0
	rig.grip = 0.22
	if art.fitting:
		point = art.claw
		rig.grip = art.grip
		size = 1.85
		var held := art.get_node("HeldFruit")
		if held.get_child_count():
			carried = held.get_child(0).sprite
	elif art.arms.player.assigned_animation == &"pickup":
		var t := art.arms.player.current_animation_position
		var reach := smoothstep(0.04, 0.36, t) * (1.0 - smoothstep(0.78, 1.05, t))
		size += 0.85 * reach
		rig.grip = smoothstep(0.32, 0.39, t) * (1.0 - smoothstep(0.76, 0.94, t))
		var contact := art._gaze + art.FRUIT_CENTER
		if art.arms.held.visible:
			carried = art.arms.held
			contact = art.to_local(carried.global_position) + art.FRUIT_CENTER
		point = point.lerp(contact, reach)
	rig.fruit.visible = carried != null
	if carried:
		_copy_fruit(carried)
	rig.pose(point, art._idle_gaze, art._time, size)


func _copy_fruit(source: Sprite2D) -> void:
	# Mirror the presentation only. Never detach or change a real fruit.
	rig.fruit.texture = source.texture
	rig.fruit.modulate = source.modulate
	rig.fruit.global_transform = source.global_transform
