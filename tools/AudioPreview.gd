extends Node

## Run this scene with F6. R replays the workshop, B replays the original game sounds.
const GAME := preload("res://scenes/Game.tscn")
const MIX := preload("res://scripts/audio/WorkshopMix.gd")
const Fruit := preload("res://scripts/Fruit.gd")

var game
var mix: MIX


func _ready() -> void:
	replay(false)
	if "--once" in OS.get_cmdline_user_args():
		get_viewport().gui_disable_input = true
		set_process_unhandled_key_input(false)
		# Give Movie Maker a quiet tail and let the mixer release the looping stream.
		var end := create_tween()
		end.tween_interval(18.25)
		end.tween_property(mix.breeze, "volume_db", -76.0, 0.95)
		end.tween_callback(mix.breeze.stop)
		end.tween_interval(0.5)
		end.tween_callback(get_tree().quit)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_B, KEY_R]:
		get_viewport().set_input_as_handled()
		replay.call_deferred(event.keycode == KEY_B)


func replay(baseline: bool) -> void:
	if game:
		game.free()
		mix = null
	game = GAME.instantiate()
	game.workshop.path = ""
	game.audio.enabled = not baseline
	game.audio.audition = true
	game.feedback.enabled = false
	add_child(game)
	game.order_picker._choose(game.order_picker.cards[0])
	game._camera.pan_to(960)
	for timer in [game.squirrel_peek_timer, game.fox_visit_timer, game.hedgehog_visit_timer, game.pig_visit_timer]:
		timer.stop()
	for tree in game.trees:
		tree.max_fruits = 0

	var picker: Node2D = game.robot_helper
	game.get_node("Rivet").position.x = 610
	game.crew.gear.profile(picker).parts = ["claw"]
	game.crew.gear.apply_to(picker)
	game.crew.refresh()
	var tree = game.varieties.apple
	var point: Node2D = tree.spawn_points[0]
	point.set_meta("occupied", true)
	tree._spawn_fruit_at(point.global_position, point, {"state": Fruit.State.RIPE, "left": 30.0})

	# Two queued bottles, independent of this morning's harvest. Use the real belt and dock.
	var setup: Dictionary = game.still.snapshot()
	setup.belt = true
	setup.packed = 10
	setup.batches = [{"slot": 0, "kind": &"apple", "amount": 2, "left": 4.65}]
	game.still.restore(setup)
	# Only the listening demo follows the forklift across both screens.
	game.bottle_crate.dock.dispatched.connect(game._camera.preview)
	if baseline:
		_original()
		print("Original audio. R for the workshop, B for the original.")
		return
	print("Workshop audio. R to replay, B for the original.")
	mix = game.audio


func _original() -> void:
	# Keep the four old players and their old timing confined to this A/B fixture.
	var hit := _player(preload("res://assets/audio/fruit_barrel_hit.wav"), -9)
	var pour := _player(preload("res://assets/audio/liquid_pour.wav"), -7)
	var glass := _player(preload("res://assets/audio/bottle_clink.wav"), -10)
	var wood := _player(preload("res://assets/audio/barrel_tumble.wav"), -19)
	wood.pitch_scale = 1.4
	game.hopper.barrel_delivery.connect(func(_kind, _at): hit.play())
	game.still.filling.connect(func(_duration, _elapsed): pour.play())
	game.still.filled.connect(pour.stop)
	game.still.bottle_collected.connect(func(_kind): glass.play())
	game.bottle_crate.dock.dispatched.connect(func(truck): truck.dock_clear.connect(wood.play))


func _player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = db
	game.add_child(player)
	return player
