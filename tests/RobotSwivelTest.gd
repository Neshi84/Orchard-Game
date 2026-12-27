extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/RobotSwivelTest.gd
const Idle = preload("res://scripts/robots/IdleGestures.gd")
var collector = preload("res://scenes/Rivet.tscn").instantiate()
var rivet = preload("res://scenes/Rivet.tscn").instantiate()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for robot in [collector, rivet]:
		robot.set_physics_process(false)
		root.add_child(robot)
	var ok := await _test_idle()
	ok = ok and await _test_head_visibility()
	collector.queue_free()
	rivet.queue_free()
	await process_frame
	if ok:
		print("Fixed robot facing, idle gestures, interruptions and head visibility passed")
	quit(0 if ok else 1)

func _test_idle() -> bool:
	var k = collector.artwork
	var r = rivet.artwork
	collector.configure(["tracks", "vacuum", "experimental"], Color.CORAL, "clockwork")
	rivet.configure(["tracks", "shaker", "bucket"], Color.CORAL, "vane")
	var base: Transform2D = k.tracks.transform
	var other_base: Transform2D = r.tracks.transform
	var shoulder: Vector2 = k.arms.left.position
	for art in [k, r]:
		art.idle._next = Idle.GREET
		art.idle._wait = 0.0
	# Let each gesture play without the robot ever showing its back.
	for gesture in [Idle.GREET, Idle.REST]:
		for frame in 115:
			await process_frame
			assert(k.tracks.transform == base and r.tracks.transform == other_base)
			assert(k.arms.left.position == shoulder and k.arms.left.z_index == 0)
			assert(k.vacuum.position == k._shoulder() and r.clamp_head.position == r._wrist())
			assert(k.vacuum.visible and k.arms.left.visible and not k.arms.right.visible)
			assert(r.clamp_head.visible and not r.arms.left.visible)
			for art in [k, r]:
				assert(art.transform.determinant() > 0.0)
				assert(art.engine.position.is_equal_approx(art._body + Vector2(-50,-116)))
				assert(absf(art.head.rotation) < 0.5)
			if frame == 50:
				assert(k.idle.gesture == gesture and r.idle.gesture == gesture)
				if gesture == Idle.GREET:
					assert(k._idle_gaze.x > 0 and r._basket.y < -50)
				else:
					assert(k.head.asleep and r.head.asleep)
		for art in [k, r]:
			assert(art.idle.gesture == -1)
			art.idle._wait = 0.0
	assert(k.head.phase > 3.0 and r.head.phase > 3.0)
	await process_frame
	assert(k.idle.gesture == Idle.GREET and r.idle.gesture == Idle.GREET)
	k.walk(2.0)
	r.working = true
	await process_frame
	assert(k.idle.gesture == -1 and r.idle.gesture == -1)
	return k._wave == 0.0 and r._wave == 0.0

func _test_head_visibility() -> bool:
	var art = collector.artwork
	art.set_physics_process(false)
	collector.position = Vector2(160, 240)
	var head = art.head
	var wheel: Sprite2D = head._mechanism.get_node("Wheel")
	head.animate(0.1, Vector2.RIGHT, 1.0, false, false)
	await process_frame
	var start := wheel.frame
	var clock: float = head.phase
	var redraws := [0]
	head.draw.connect(func(): redraws[0] += 1)
	# Moving out of view should advance time without touching the drawn wheel.
	collector.position.x = -1000
	head.animate(0.5, Vector2.RIGHT, 0.0, false, true)
	assert(wheel.frame == start and head.phase > clock)
	assert(head._copper.get_shader_parameter("opening") == 1.0)
	collector.position.x = 160
	head.animate(0.0, Vector2.RIGHT, 0.0, false, true)
	assert(wheel.frame != start)
	assert(head._copper.get_shader_parameter("opening") == 0.0)
	var resumed := wheel.frame
	for i in 5:
		head.animate(0.1, Vector2.RIGHT, 1.0, false, false)
		await process_frame
	assert(redraws[0] == 0 and wheel.frame != resumed)
	return head._copper.get_shader_parameter("opening") == 1.0
