extends SceneTree

## Reuse the performance audit's workload. See docs/DEVELOPMENT.md for run modes.
const EXTRA_TREES := [-750, -475, 2110, 2380, 2650, 2920, 3190, 3460]
const HEADS := ["classic", "clockwork", "signal", "tesla", "steam", "beacon", "vane"]
const KITS := [[], ["claw", "bucket"], ["shaker", "bucket", "twin"],
	["vacuum", "experimental", "tracks"]]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var headless := DisplayServer.get_name() == "headless"
	if args.size() < 2 or args.size() > 3 or args[0] not in ["2", "8", "24"] \
			or args[1] not in ["basic", "mixed"] or (args.size() == 3 and args[2] not in ["center", "right", "pan"]):
		printerr("Expected -- <2|8|24> <basic|mixed> [center|right|pan]")
		quit(2)
		return
	var count := int(args[0])
	var view := args[2] if args.size() == 3 else "center"
	var scene := load("res://scenes/Game.tscn") as PackedScene
	seed(377)
	var game = scene.instantiate()
	game.workshop.path = ""
	root.add_child(game)
	if not _populate(game, count, args[1], view):
		printerr("Orchard fixture no longer matches the game. Check planting, crew and upgrades.")
		game.queue_free()
		quit(1)
		return

	var warmup := 1200 if headless else 420
	var ticks := 1800 if headless else 360
	if view == "pan":
		ticks = 600
	var start := Engine.get_physics_frames()
	while Engine.get_physics_frames() - start < warmup:
		await process_frame
	var times: Array[float] = []
	var draws: Array[int] = []
	start = Engine.get_physics_frames()
	var last := Time.get_ticks_usec()
	while Engine.get_physics_frames() - start < ticks:
		if view == "pan":
			var phase := TAU * (Engine.get_physics_frames() - start) / ticks
			game._camera.pan_to(960 + 1920 * sin(phase))
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	times.sort()
	draws.sort()
	var n := times.size()
	var middle := floori((n - 1) * 0.5)
	print(JSON.stringify({
		"godot": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"trees": game.trees.size(), "robots": count, "kit": args[1], "camera": view,
		"frames": n, "ticks": Engine.get_physics_frames() - start, "warmup_ticks": warmup,
		"median_ms": times[middle], "p95_ms": times[ceili(n * 0.95) - 1],
		"p99_ms": times[ceili(n * 0.99) - 1],
		"over_16_67_ms": times.filter(func(ms): return ms > 16.667).size(),
		"median_draws": null if headless else draws[middle], "end_nodes": get_node_count(),
	}))
	game.queue_free()
	# Allow queued frees and audio to drain outside the measurement window.
	for i in 6:
		await process_frame
		OS.delay_msec(25)
	quit()

func _populate(game, count: int, kit: String, view: String) -> bool:
	game.order_picker._choose(game.order_picker.cards[2])
	game._camera.pan_to(960)
	if count > 2 or view == "pan":
		game.gold = 100
	if count > 2:
		for i in EXTRA_TREES.size():
			if not game.planting_error(EXTRA_TREES[i]).is_empty():
				return false
			game._add_tree([&"apple", &"plum", &"pear"][i % 3], EXTRA_TREES[i], false, &"")
	for i in count - 2:
		game._spawn_helper("rivet")
	game.workshop.assembly.built["rivet"] = count - 2
	if kit == "mixed":
		for i in game._helpers.size():
			var robot = game._helpers[i]
			var profile = game.crew.gear.profile(robot)
			profile.head = HEADS[i % HEADS.size()]
			profile.parts = KITS[i % KITS.size()].duplicate()
			game.crew.gear.apply_to(robot)
	game.crew.refresh()
	if view == "right":
		game._camera.pan_to(2880)
	elif view == "pan":
		for i in 3:
			if not game.still.upgrade_tank():
				return false
		game.fox_den.lanterns = 3
		game.fox_den.deposit("gold")
	return game._helpers.size() == count and game.trees.size() == (3 if count == 2 else 11)
