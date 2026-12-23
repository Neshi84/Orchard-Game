extends SceneTree

## godot --headless --fixed-fps 60 --path . --script tests/RobotSwivelTest.gd
const Swivel = preload("res://scripts/RobotSwivel.gd")
var kettle = preload("res://scenes/RobotHelper.tscn").instantiate()
var rivet = preload("res://scenes/Rivet.tscn").instantiate()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for robot in [kettle, rivet]:
		robot.set_physics_process(false)
		root.add_child(robot)
	kettle.artwork.idle(0.0)
	var ok := await _test_turns()
	kettle.queue_free()
	rivet.queue_free()
	await process_frame
	if ok:
		print("Robot swivels, idle gestures and interruptions passed")
	quit(0 if ok else 1)

func _test_turns() -> bool:
	var k = kettle.artwork
	var r = rivet.artwork
	kettle.configure(["tracks", "vacuum", "experimental"], Color.CORAL)
	rivet.configure(["tracks", "shaker"], Color.CORAL)
	var base: Transform2D = k.tracks.transform
	var other_base: Transform2D = r.tracks.transform
	for art in [k, r]:
		art.swivel._next = Swivel.TURN
		art.swivel._wait = 0.0
	var last := 0.0
	for frame in 134:
		await process_frame
		assert(k.swivel.yaw >= last and is_equal_approx(k.swivel.yaw, r.swivel.yaw))
		last = k.swivel.yaw
		assert(k.tracks.transform == base and r.tracks.transform == other_base)
		assert(k.chassis.transform.determinant() > 0)
		if frame == 90:
			assert(k.vacuum.position.x < 0 and r.clamp_head.position.x < 0)
			assert(not k.head.visible and not k.held.visible)
	assert(last > 6.2)
	for i in 4:
		await process_frame
	assert(k.head.visible and not k.swivel.visible and not r.swivel.visible)
	assert(k.vacuum.position == k.socket and k.arm.position == k.shoulder)
	for art in [k, r]:
		art.swivel.gesture = Swivel.TURN
		art.swivel.progress = 0.58
	await process_frame
	var before: float = absf(k.swivel.yaw)
	for i in 15:
		k.walk(2.0, 1.0 / 60)
		r.walk(2.0)
		await process_frame
		if i == 0:
			assert(absf(k.swivel.yaw) < before and k.swivel.visible)
	assert(not k.swivel.visible and not r.swivel.visible)
	for art in [k, r]:
		art.swivel.gesture = Swivel.GREET
		art.swivel.progress = 0.45
	await process_frame
	assert(k.arm.rotation > 1.0 and r._basket.y < -50)
	k.pick_up(1.0)
	r.working = true
	await process_frame
	assert(k.swivel.gesture == -1 and r.swivel.gesture == -1)
	return k.player.current_animation == &"pickup" and not r.swivel.visible
