extends Node2D

## One pool for all moving sources. The orchard keeps running outside the listener's view.
signal started(cue: StringName, voice: AudioStreamPlayer2D)

const LIMIT := 6
const BACKGROUND := [
	&"bird",
	&"cicada",
	&"sweep",
	&"step",
	&"roll",
	&"tracks",
	&"creak",
	&"bee",
	&"hello",
	&"sleep",
	&"gate",
	&"start",
	&"stop"
]
const WOOD := preload("res://assets/audio/workshop/drop2.wav")
const REST := preload("res://assets/audio/workshop/rest.wav")
const CUES := {
	&"pluck":
	{
		"takes": [preload("res://assets/audio/workshop/pluck1.wav"), preload("res://assets/audio/workshop/pluck2.wav")],
		"bus": &"Robots",
		"db": -6.5,
		"gap": 0.18
	},
	&"drop":
	{"takes": [preload("res://assets/audio/workshop/drop1.wav"), WOOD], "bus": &"Machinery", "db": -9.5, "gap": 0.22},
	&"wood": {"takes": [WOOD], "bus": &"Machinery", "db": -14.5, "gap": 0.25, "pitch": 0.76},
	&"fill":
	{
		"takes": [preload("res://assets/audio/workshop/fill1.wav"), preload("res://assets/audio/workshop/fill2.wav")],
		"bus": &"Machinery",
		"db": -12.5,
		"gap": 0.18,
		"sync": true
	},
	&"grip": {"takes": [preload("res://assets/audio/workshop/grip.wav")], "bus": &"Machinery", "db": -9.5, "gap": 0.22},
	&"seat":
	{
		"takes": [preload("res://assets/audio/workshop/seat1.wav"), preload("res://assets/audio/workshop/seat2.wav")],
		"bus": &"Machinery",
		"db": -5.5,
		"gap": 0.25
	},
	&"full":
	{
		"takes": [preload("res://assets/audio/workshop/full.wav")],
		"bus": &"Machinery",
		"db": -5.5,
		"gap": 0.65,
		"priority": true
	},
	&"approach":
	{
		"takes": [preload("res://assets/audio/workshop/approach.wav")],
		"bus": &"Robots",
		"db": -21.0,
		"gap": 1.5,
		"sync": true
	},
	&"lift":
	{
		"takes": [preload("res://assets/audio/workshop/lift.wav")],
		"bus": &"Robots",
		"db": -8.5,
		"gap": 1.5,
		"priority": true,
		"sync": true
	},
	&"bird": {"takes": [preload("res://assets/audio/workshop/bird.wav")], "bus": &"Ambience", "db": -32.0, "gap": 8.0},
	&"cicada":
	{"takes": [preload("res://assets/audio/workshop/cicada.wav")], "bus": &"Ambience", "db": -39.0, "gap": 14.0},
	&"reach":
	{
		"takes": [preload("res://assets/audio/workshop/reach.wav")],
		"bus": &"Robots",
		"db": -23.0,
		"gap": 0.63,
		"sync": true
	},
	&"shake": {"takes": [preload("res://assets/audio/workshop/shake.wav")], "bus": &"Robots", "db": -16.0, "gap": 0.64},
	&"sweep": {"takes": [preload("res://assets/audio/workshop/sweep.wav")], "bus": &"Robots", "db": -18.0, "gap": 0.54},
	&"step": {"takes": [preload("res://assets/audio/workshop/step.wav")], "bus": &"Robots", "db": -24.0, "gap": 0.36},
	&"roll": {"takes": [preload("res://assets/audio/workshop/roll.wav")], "bus": &"Robots", "db": -25.0, "gap": 0.53},
	&"tracks":
	{"takes": [preload("res://assets/audio/workshop/tracks.wav")], "bus": &"Robots", "db": -24.0, "gap": 0.59},
	&"creak": {"takes": [preload("res://assets/audio/workshop/creak.wav")], "bus": &"Robots", "db": -23.0, "gap": 1.6},
	&"bee": {"takes": [preload("res://assets/audio/workshop/bee.wav")], "bus": &"Robots", "db": -25.0, "gap": 2.2},
	&"hello": {"takes": [preload("res://assets/audio/workshop/hello.wav")], "bus": &"Robots", "db": -23.0, "gap": 16.0},
	&"sleep": {"takes": [REST], "bus": &"Robots", "db": -28.0, "gap": 13.0},
	&"gate":
	{"takes": [preload("res://assets/audio/workshop/gate.wav")], "bus": &"Machinery", "db": -21.0, "gap": 0.38},
	&"lid": {"takes": [preload("res://assets/audio/workshop/lid.wav")], "bus": &"Machinery", "db": -15.0, "gap": 0.39},
	&"belt":
	{
		"takes": [preload("res://assets/audio/workshop/belt.wav")],
		"bus": &"Machinery",
		"db": -24.0,
		"gap": 0.58,
		"sync": true
	},
	&"start":
	{"takes": [preload("res://assets/audio/workshop/start.wav")], "bus": &"Machinery", "db": -19.0, "gap": 1.0},
	&"stop": {"takes": [REST], "bus": &"Machinery", "db": -24.0, "gap": 1.0},
	&"collect":
	{
		"takes": [preload("res://assets/audio/bottle_clink.wav")],
		"bus": &"Machinery",
		"db": -12.0,
		"gap": 0.14,
		"priority": true
	},
}

var enabled := true
var audition := false
var voices: Array[AudioStreamPlayer2D] = []
var breeze := AudioStreamPlayer.new()
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _next := {}
var _last := {}
var _following := {}
var _motion_after := 0.0
var _idle_after := 7.0


func _ready() -> void:
	if not enabled:
		set_process(false)
		breeze.free()
		return
	for i in LIMIT:
		var voice := AudioStreamPlayer2D.new()
		voice.max_distance = 1410
		voice.attenuation = 0.31
		voice.panning_strength = 0.58
		add_child(voice)
		voices.append(voice)
	add_child(breeze)
	breeze.bus = &"Ambience"
	breeze.stream = preload("res://assets/audio/workshop/grove.wav")
	breeze.volume_db = -70
	breeze.play()
	create_tween().tween_property(breeze, "volume_db", -27.0, 0.75)


func bind_world(game) -> void:
	if not enabled:
		return
	var hopper = game.hopper
	hopper.received.connect(func(): play(&"drop", hopper.global_position))
	hopper.transferred.connect(func(_kind): play(&"gate", hopper.global_position))
	hopper.get_node("Artwork").landed.connect(func(at): play(&"wood", at))
	watch_station(game.still)
	var wildlife := Timer.new()
	add_child(wildlife)
	wildlife.one_shot = true
	wildlife.timeout.connect(_wildlife.bind(wildlife))
	wildlife.start(0.49 if audition else _rng.randf_range(3.0, 7.0))


func _wildlife(timer: Timer) -> void:
	var bird := audition or _rng.randf() < 0.64
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var location := view.position + view.size * Vector2(_rng.randf_range(0.16, 0.84), 0.42 if bird else 0.8)
	play(&"bird" if bird else &"cicada", location)
	timer.start(14.7 if timer.wait_time < 1.0 else _rng.randf_range(13.0, 33.0))


func watch_robot(robot) -> void:
	if not enabled:
		return
	robot.tool_action.connect(func(action, at): play(action, at))
	robot.travelling.connect(_travel.bind(robot))
	robot.airborne.connect(func(): play(&"bee", robot.global_position, robot))
	robot.artwork.extending.connect(func(): play(&"reach", robot.global_position, null, robot.artwork.rate))
	robot.artwork.idle_started.connect(_idle.bind(robot))


func _travel(robot) -> void:
	if _time < _motion_after:
		return
	var cue := &"step"
	var pitch := 1.0
	if robot._skin == "mossy":
		cue = &"creak"
	elif robot.artwork.wheels:
		cue = &"roll"
		if robot._skin == "racer":
			pitch = 1.28
	elif robot.artwork.tracks.visible:
		cue = &"tracks"
	if play(cue, robot.global_position, robot, pitch):
		_motion_after = _time + 0.34


func _idle(greeting: bool, robot: Node2D) -> void:
	if not audition and _time >= _idle_after and play(&"hello" if greeting else &"sleep", robot.global_position):
		_idle_after = _time + _rng.randf_range(13.0, 27.0)


func watch_station(station) -> void:
	station.filling.connect(_pour.bind(station))
	station.heating_changed.connect(_heat.bind(station))
	station.arm_installed.connect(_line)
	station.conveyor.moving_started.connect(func(at): play(&"belt", at))
	station.bottle_collected.connect(_collect.bind(station))


func _heat(active: bool, station: Node2D) -> void:
	play(&"start" if active else &"stop", station.global_position)


func _pour(duration: float, elapsed: float, station) -> void:
	if duration - elapsed <= 0.025:
		return
	var length: float = CUES[&"fill"].takes[0].get_length()
	var rate := length / duration
	play(&"fill", station.bottle_spawn_point.global_position, null, rate, elapsed * rate)


func _collect(_kind: StringName, station) -> void:
	if not station.conveyor.arm:
		var origin: Vector2 = station.bottle_spawn_point.global_position
		play(&"collect", station.bottle_crate.global_position if station.conveyor_installed else origin)


func _line(arm, dock) -> void:
	arm.gripped.connect(func(at): play(&"grip", at))
	dock.placed.connect(func(full): play(&"full" if full else &"seat", dock.opening()))
	dock.available.connect(func(): play(&"wood", dock.global_position))
	dock.dispatched.connect(_dispatch)
	if dock.busy:
		# A full restored crate still gets a truck, without another completion sound.
		_dispatch(dock.forklift)


func _dispatch(truck) -> void:
	truck.departed.connect(func(): play(&"approach", truck.global_position, truck), CONNECT_ONE_SHOT)
	truck.engaged.connect(func(): play(&"lift", truck.global_position, truck), CONNECT_ONE_SHOT)


func _process(delta: float) -> void:
	_time += delta
	if _following.is_empty():
		return
	for voice: AudioStreamPlayer2D in _following.keys():
		if voice.playing and is_instance_valid(_following[voice]):
			voice.global_position = _following[voice].global_position
		else:
			_following.erase(voice)


func play(cue: StringName, at: Vector2, follow: Node2D = null, rate := 1.0, offset := 0.0) -> bool:
	# Reject before spending a cooldown or a voice. A hidden orchard can keep working.
	if not enabled or _time < _next.get(cue, 0.0) or get_tree().paused:
		return false
	if not get_viewport_rect().grow(96).has_point(get_canvas_transform() * at):
		return false
	var spec: Dictionary = CUES[cue]
	var free: AudioStreamPlayer2D
	var active := 0
	var identical := 0
	var budget := 1.6
	for voice in voices:
		if voice.playing:
			active += 1
			budget -= voice.volume_linear
			if voice.stream in spec.takes:
				identical += 1
		elif not free:
			free = voice
	# Limit background activity to two slots. Leave room for object contacts and completion.
	var limit := 2 if cue in BACKGROUND else 4
	if cue in [&"pluck", &"drop", &"fill"]:
		limit = 5
	if not free or identical >= 2 or (active >= limit and not spec.get("priority", false)):
		return false
	var index: int = (_last.get(cue, -1) + 1) % spec.takes.size()
	_last[cue] = index
	_next[cue] = _time + spec.gap
	_following.erase(free)
	if follow:
		_following[free] = follow
	free.global_position = at
	free.stream = spec.takes[index]
	free.bus = spec.bus
	# Share 1.6 linear gain, preserving space for later contacts. Master limits the combined mix.
	var level := db_to_linear(spec.db - _rng.randf_range(0.0, 1.4))
	free.volume_linear = minf(level, budget - 0.17 * (LIMIT - active - 1))
	free.pitch_scale = rate if spec.get("sync", false) else rate * spec.get("pitch", 1.0) * _rng.randf_range(0.96, 1.04)
	free.play(offset)
	started.emit(cue, free)
	return true
