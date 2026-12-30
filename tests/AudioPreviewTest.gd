extends SceneTree

const PREVIEW := preload("res://tools/AudioPreview.tscn")
const Fruit := preload("res://scripts/Fruit.gd")
var scene
var heard: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var buses := AudioServer.bus_count
	scene = PREVIEW.instantiate()
	root.add_child(scene)
	assert(scene.game.workshop.path.is_empty())
	assert(scene.mix.breeze.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	assert(scene.mix.breeze.bus == &"Ambience" and scene.mix.breeze.playing)
	assert(not scene.game.hopper.accept_pickup(&"apple", null, "no reservation"))
	scene.mix.started.connect(_check_contact)
	for i in 1040:
		await process_frame
	print("Contacts ", " ".join(heard))
	var contacts := heard.filter(func(cue): return cue not in [&"step", &"bird"])
	assert(
		(
			" ".join(contacts)
			== "reach pluck drop gate wood stop fill belt fill grip belt seat grip full approach lift wood"
		)
	)
	assert(heard.count(&"bird") == 2 and &"step" in heard)
	assert(scene.game.bottle_counts.apple == 2 and scene.game.bottle_crate.dock.packed == 0)
	assert(scene.game.barrels[0].current_amount == 1)
	scene.replay(true)
	assert(scene.mix == null and not scene.game.audio.enabled and AudioServer.bus_count == buses)
	assert(scene.game.workshop.path.is_empty())
	scene.replay(false)
	await process_frame
	_check_budget()
	await _rush(2, 1)
	await _rush(8, 2)
	await _rush(24, 4)
	scene.queue_free()
	await process_frame
	assert(AudioServer.bus_count == buses)
	OS.delay_msec(100)
	await process_frame
	print("Workshop audio contacts, replay, camera, voice limits and crowded harvest passed")
	quit()


func _check_contact(cue: StringName, voice: AudioStreamPlayer2D) -> void:
	var game = scene.game
	var dock = game.bottle_crate.dock
	heard.append(cue)
	assert(voice.playing and voice.bus == scene.mix.CUES[cue].bus)
	match cue:
		&"pluck":
			assert(game.varieties.apple.active_fruits.front().state == Fruit.State.PICKED)
		&"drop":
			assert(game.hopper.stored == 1 and not game.hopper.receipt.is_stopped())
		&"fill":
			# The sound starts with the piston stroke, just before liquid appears.
			assert(game.still.bottler.motion.is_running() and voice.pitch_scale == 1.0)
			assert(is_equal_approx(voice.stream.get_length(), game.still.bottle_fill_time))
		&"grip":
			assert(game.still.conveyor.arm.busy)
		&"seat":
			assert(dock.packed == 11)
		&"full":
			assert(dock.packed == 12)
		&"approach":
			assert(dock.busy and dock.packed == 12)
		&"lift":
			assert(dock.crate.get_parent() == dock.forklift.carriage)
	# Fixed-step tests outrun the audio thread. Check dispatch here and saturation separately.
	voice.stop.call_deferred()


func _check_budget() -> void:
	var mix = scene.mix
	var center := Vector2(960, 540)
	var camera = scene.game._camera
	camera.pan_to(-960)
	assert(not mix.play(&"pluck", center))
	camera.pan_to(960)
	paused = true
	assert(not mix.play(&"pluck", center))
	paused = false
	assert(mix.play(&"pluck", center))
	assert(not mix.play(&"pluck", center))
	for cue in [&"fill", &"drop", &"grip"]:
		assert(mix.play(cue, center))
	assert(not mix.play(&"seat", center))
	assert(mix.play(&"full", center) and mix.play(&"lift", center))
	assert(not mix.play(&"bird", center))
	var volume := 0.0
	for voice in mix.voices:
		assert(voice.playing and voice.global_position == center)
		volume += voice.volume_linear
	assert(volume <= 1.6001 and mix.voices.size() == 6)


func _rush(count: int, machines: int) -> void:
	scene.replay(false)
	var game = scene.game
	var mix = scene.mix
	game.hopper.level = 4
	game.hopper.can_route = Callable()
	var tree = game.varieties.apple
	var point: Vector2 = tree.spawn_points[0].global_position
	for i in count - 2:
		game._spawn_helper("rivet")
	for i in count:
		var robot = game._helpers[i]
		robot.position.x = point.x + 124
		robot.configure(["claw"], Color.TRANSPARENT)
		if i:
			tree._spawn_fruit_at(point, null, {"state": Fruit.State.RIPE, "left": 15.0})
	# Extra nozzles fill together while the claws are working.
	var stations := []
	for i in machines:
		var station = preload("res://scenes/Still.tscn").instantiate()
		station.position = Vector2(400 + 300 * i, 750)
		game.add_child(station)
		mix.watch_station(station)
		station.distill_time = 0.84
		assert(station.start_distilling(5))
		stations.append(station)
	heard.clear()
	var max_active := 0
	mix.started.connect(func(cue, _player): heard.append(cue))
	for i in 200:
		await process_frame
		var active := 0
		for voice in mix.voices:
			if voice.playing:
				active += 1
		max_active = maxi(active, max_active)
		if game.hopper.stored == count:
			break
	assert(game.hopper.stored == count and game.hopper.reserved == 0)
	assert(heard.count(&"pluck") == 1 and heard.count(&"drop") == 1)
	assert(heard.count(&"fill") == 1)
	for station in stations:
		assert(station.state == station.State.WAITING_FOR_PICKUP)
	assert(mix.voices.size() == 6 and max_active <= 6)
	print("Rivets %d, nozzles %d, cues %d, peak voices %d" % [count, machines, heard.size(), max_active])
