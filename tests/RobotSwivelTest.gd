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
	ok = ok and await _test_artwork_visibility()
	ok = ok and await _test_retained_layers()
	ok = ok and await _test_head_visibility()
	ok = ok and _test_goggles()
	ok = ok and _test_standalone_picker()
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

func _test_artwork_visibility() -> bool:
	var art = collector.artwork
	collector.position = Vector2(-1000, 300)
	await process_frame
	var draws := [0, 0, 0, 0, 0]
	var layers := [art, art.foreground, art.engine, art.vacuum, art.tracks]
	for i in layers.size():
		layers[i].draw.connect(func(): draws[i] += 1)
	var clock: float = art.vacuum.clock
	var distance: float = art.tracks.travel
	for i in 5:
		art.walk(2.0)
		await process_frame
	assert(draws == [0, 0, 0, 0, 0])
	assert(art.vacuum.clock > clock and art.tracks.travel == distance + 10.0)
	collector.position.x = 160
	await process_frame
	assert(draws == [1, 0, 1, 1, 1])
	# Several physics poses in one frame need one body redraw.
	var before: int = draws[0]
	for i in 3:
		art._physics_process(1.0 / 60.0)
	await process_frame
	assert(draws[0] == before + 1 and draws[4] == 1)
	art.sparkle = 1.0
	await process_frame
	art.sparkle = 0.0
	await process_frame
	await process_frame
	# Show the effect, clear it once, then leave the empty layer alone.
	return draws[1] == 2

func _test_retained_layers() -> bool:
	var art = collector.artwork
	var engine = art.engine
	var layers := [art._gauge, art.vacuum._rim, art.vacuum._bell, engine._flywheel, engine._glass, engine._cage]
	var draws := [0, 0, 0, 0, 0, 0]
	for i in layers.size():
		layers[i].draw.connect(func(): draws[i] += 1)
	for i in 5:
		await process_frame
	assert(draws == [0, 0, 0, 0, 0, 0])
	art.boost.charge = 0.6
	for i in 5:
		await process_frame
	assert(draws == [0, 0, 0, 0, 1, 1] and engine._sparks.visible)
	var count: int = engine.get_child_count()
	collector.configure(["twin"], Color.CORAL, "clockwork")
	await process_frame
	assert(not engine._glass.visible and not engine._cage.visible and not engine._sparks.visible)
	collector.configure(["tracks", "vacuum", "experimental"], Color.CORAL, "clockwork")
	await process_frame
	assert(engine._glass.visible and engine._cage.visible and not engine._sparks.visible)
	return engine.get_child_count() == count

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

func _test_goggles() -> bool:
	var head = collector.artwork.head
	head.animate(0.0, Vector2.LEFT, 0.5, false, false)
	# A head swap in a paused preview must preserve the current gaze and blink.
	for style in head.STYLES:
		head.style = style
		var frame: Transform2D = head._goggles.transform
		var eyes: ShaderMaterial = head._goggles.material
		assert(eyes.get_shader_parameter("focus") == Vector2.LEFT)
		assert(eyes.get_shader_parameter("opening") == 0.5)
		head.animate(0.0, Vector2.UP, 1.0, true, false)
		assert(eyes.get_shader_parameter("smiling") and eyes.get_shader_parameter("opening") == 0.0)
		head.animate(0.0, Vector2.RIGHT, 1.0, false, true)
		assert(not eyes.get_shader_parameter("smiling") and eyes.get_shader_parameter("opening") == 0.0)
		assert(head._goggles.transform == frame)
		head.animate(0.0, Vector2.LEFT, 0.5, false, false)
	head.style = head.DEFAULT
	return is_zero_approx(head._goggles.rotation) and head._goggles.position == head.CLASSIC_FRAME.get_center()

func _test_standalone_picker() -> bool:
	var picker = collector.get_node("FruitPicker")
	var choices := picker.get_node("Contents/FruitChoices") as Control
	assert(choices.get_child_count() == 0)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	for i in 2:
		picker.open_on_click(click)
		assert(choices.get_child_count() == 3)
		picker.hide()
	var apple := choices.get_node("apple") as CheckButton
	apple.button_pressed = true
	apple.pressed.emit()
	return collector.selected_fruit == &"apple"
