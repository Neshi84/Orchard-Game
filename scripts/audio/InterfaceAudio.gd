extends Node

## The menu and Game each own one. Sound preferences are independent of workshop saves.
signal started(cue: StringName)

const BUSES := [&"Master", &"Ambience", &"Robots", &"Machinery", &"UI"]
const PAGE := preload("res://assets/audio/workshop/page.wav")
const PRESS := preload("res://assets/audio/workshop/press.wav")
const FIT := preload("res://assets/audio/workshop/fit.wav")
const SAMPLES := {
	&"Robots": [preload("res://assets/audio/workshop/pluck1.wav"), -9.5],
	&"Machinery": [preload("res://assets/audio/workshop/seat1.wav"), -8.5],
	&"Ambience": [preload("res://assets/audio/workshop/bird.wav"), -27.0],
}
# Stream, trim in dB, pitch and priority. Resolve competing responses before playback.
const CUES := {
	&"press": [PRESS, -15.0, 1.0, 1],
	&"open": [PAGE, -19.0, 1.04, 2],
	&"close": [PAGE, -20.0, 0.83, 1],
	&"inventory": [FIT, -14.0, 0.8, 2],
	&"notice": [PRESS, -17.0, 1.28, 2],
	&"blocked": [preload("res://assets/audio/workshop/blocked.wav"), -16.0, 1.0, 4],
	&"buy": [preload("res://assets/audio/workshop/coin.wav"), -12.0, 1.0, 3],
	&"fit": [FIT, -11.0, 1.0, 4],
	&"ship": [preload("res://assets/audio/workshop/stamp.wav"), -10.0, 1.0, 4],
	&"reward": [preload("res://assets/audio/workshop/reward.wav"), -8.0, 1.0, 5],
	&"unlock": [preload("res://assets/audio/workshop/start.wav"), -11.0, 1.15, 5],
	&"save": [preload("res://assets/audio/workshop/save.wav"), -15.0, 1.0, 5],
}

var path := "user://audio.cfg"
var enabled := true
var levels := {}
var muted := false
var _players: Array[AudioStreamPlayer] = []
var _queued := &""
var _last := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.bus = &"UI"
		_players.append(player)
	load_levels()


func load_levels() -> void:
	var prefs := ConfigFile.new()
	if path != "" and FileAccess.file_exists(path):
		if prefs.load(path) != OK:
			prefs.clear()
	for bus in BUSES:
		var value = prefs.get_value("volume", bus, 100)
		set_level(bus, value if value is int else 100)
	var saved_mute = prefs.get_value("volume", "muted", false)
	set_muted(saved_mute is bool and saved_mute)


func set_level(bus: StringName, percent: int) -> void:
	levels[bus] = clampi(percent, 0, 100)
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, levels[bus] / 100.0)))
	AudioServer.set_bus_mute(index, levels[bus] == 0 or (bus == &"Master" and muted))


func set_muted(value: bool) -> void:
	muted = value
	set_level(&"Master", levels.Master)


func save_levels() -> bool:
	if path.is_empty():
		return true
	var prefs := ConfigFile.new()
	for bus in BUSES:
		prefs.set_value("volume", bus, levels[bus])
	prefs.set_value("volume", "muted", muted)
	return prefs.save(path) == OK


func watch(panel: Control, opening := &"open") -> void:
	panel.visibility_changed.connect(_panel_changed.bind(panel, opening))


func _panel_changed(panel: Control, opening: StringName) -> void:
	if panel.is_inside_tree():
		play(opening if panel.visible else &"close")


func play(cue: StringName) -> void:
	if not enabled or not is_inside_tree() or muted:
		return
	if _queued == &"":
		_flush.call_deferred()
	elif CUES[_queued][3] > CUES[cue][3]:
		return
	_queued = cue


func preview(bus: StringName) -> void:
	if muted or not enabled or levels[bus] == 0:
		return
	if not SAMPLES.has(bus):
		play(&"press")
		return
	# A single sample on release lets players balance the orchard even while paused.
	var player := _players[1]
	player.bus = bus
	player.stream = SAMPLES[bus][0]
	player.volume_db = SAMPLES[bus][1]
	player.pitch_scale = 1.0
	player.play()


func _flush() -> void:
	var cue := _queued
	_queued = &""
	var now := Time.get_ticks_msec()
	if muted or now < _last.get(cue, 0):
		return
	_last[cue] = now + (350 if cue == &"blocked" else 85)
	var player := _players[0]
	if player.playing:
		player = _players[1]
	if player.playing and CUES[cue][3] < 3:
		return
	var spec: Array = CUES[cue]
	player.bus = &"UI"
	player.stream = spec[0]
	player.volume_db = spec[1]
	player.pitch_scale = spec[2]
	player.play()
	started.emit(cue)
