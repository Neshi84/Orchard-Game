extends Node2D

## Kettle's original pistons, wrists and hinged tines, in atlas coordinates.
## Share the motion clips across all Rivets, keeping just the arm rig and
## its chassis pivot. The pickup clip calls close_grip at contact.
signal grip_closed
const MOTION := preload("res://assets/robot_motion.tres")
const GAIT_SPEED := 170.0
static var _motions: AnimationLibrary

@onready var player: AnimationPlayer = $AnimationPlayer
@onready var _chassis: Node2D = $Chassis
@onready var _origin := position
@onready var _pivot := _chassis.position
@onready var right: Node2D = $Chassis/FarArmMount
@onready var left: Node2D = $Chassis/NearArmMount
@onready var wrist: Node2D = $Chassis/FarArmMount/FarArm/Wrist
@onready var held: Sprite2D = $Chassis/FarArmMount/FarArm/Wrist/HeldFruit
@onready var _collar := Vector2(0, right.position.y)
var _grasp := Vector2.ZERO
var _fruit_scale := Vector2.ONE
var _fruit_angle := 0.0
var offset: Vector2:
	get: return (_chassis.position - _pivot) * scale

func _ready() -> void:
	right.z_index = -1
	if not _motions:
		_motions = AnimationLibrary.new()
		for clip in MOTION.get_animation_list():
			var anim: Animation = MOTION.get_animation(clip).duplicate()
			for track in range(anim.get_track_count() - 1, -1, -1):
				var path := String(anim.track_get_path(track))
				# Keep waves and engine recoil separate from pickup keyframes.
				if path.begins_with("Chassis/FarArm") or path.begins_with("Chassis/NearArm"):
					var arm := path.get_slice("/", 1).get_slice(":", 0)
					anim.track_set_path(track, NodePath(path.replace("Chassis/", "Chassis/" + arm + "Mount/")))
				elif not path.begins_with("Chassis:") and path != ".":
					anim.remove_track(track)
			_motions.add_animation(clip, anim)
	player.add_animation_library(&"", _motions)
	# Update the wrist before the body and held fruit follow its pose.
	player.process_physics_priority = -1
	player.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	player.play(&"idle")

func equip(use_right: bool, use_left: bool) -> void:
	right.visible = use_right
	left.visible = use_left

func travel(speed: float) -> void:
	if player.current_animation == &"pickup":
		return
	var clip := &"idle" if is_zero_approx(speed) else &"walk"
	var rate := 1.0 if clip == &"idle" else speed / GAIT_SPEED
	if player.current_animation != clip or not is_equal_approx(player.get_playing_speed(), rate):
		player.play(clip, 0.09, rate, rate < 0.0)

func close_grip() -> void:
	grip_closed.emit()

func pick_up(rate: float) -> void:
	player.play(&"pickup", 0.09, rate)
	await grip_closed

func finish_pickup() -> void:
	await player.animation_finished
	held.hide()
	held.texture = null
	player.play(&"idle", 0.12)

func pose(body: Vector2, wave: float, kick: float, phase: float) -> void:
	# The original clips tip the whole chassis around the waist. Pivot
	# the arms at the collar so neither shoulder slides across Rivet's dial.
	var pivot_shift := _collar - _collar.rotated(_chassis.rotation)
	position = _origin + body - offset + pivot_shift * scale
	var surge := TAU * 4 * phase
	left.rotation = wave + (1.0 + 0.86 * sin(surge)) * kick
	right.rotation = -(0.89 + 0.75 * cos(surge + 0.4)) * kick
	if held.visible:
		_raise_fruit(player.current_animation_position)

func lift_fruit(sprite: Sprite2D) -> void:
	held.texture = sprite.texture
	held.modulate = sprite.modulate
	_grasp = wrist.to_local(sprite.global_position)
	_fruit_scale = sprite.global_scale
	_fruit_angle = sprite.global_rotation
	sprite.hide()
	held.show()
	_raise_fruit(player.current_animation_position)

func _raise_fruit(t: float) -> void:
	var release := smoothstep(0.78, 0.93, t)
	var lift := smoothstep(0.41, 0.68, t)
	# The fruit starts at its precise contact point, then settles in the palm.
	# Use world rotation to keep the stem upright when facing left.
	var palm := wrist.to_global(_grasp.lerp(Vector2(154, 156), lift))
	var point := palm + Vector2.UP * (5.0 * lift + 17.0 * release)
	var angle := lerp_angle(_fruit_angle, 0.0, lift)
	held.global_transform = Transform2D(angle, _fruit_scale * (1.0 - release), 0.0, point)
