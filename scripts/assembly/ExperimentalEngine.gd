extends RefCounted

## Each engine winds up independently. Wait for a target and free hands
## before firing, even if the timer expires while a helper is busy.
const WIND_UP := 0.24
const DURATION := 1.55
const MAX_FRUIT := 10
const RADIUS := 260.0

var preview := false
var enabled := false
var waiting := 0.0
var elapsed := -1.0
var power := 0.0
var charge := 0.0
var speed := 1.0
var active: bool:
	get: return elapsed >= 0.0
var phase: float:
	get: return clampf((elapsed - WIND_UP) / DURATION, 0.0, 1.0)
var launching: bool:
	get: return active and phase < 0.18

func equip(on: bool) -> void:
	if enabled == on:
		return
	enabled = on
	_reset()
	if on:
		waiting = 0.35 if preview else randf_range(3.0, 7.0)

func _reset() -> void:
	elapsed = -1.0
	power = 0.0
	charge = 0.0
	speed = 1.0

func tick(delta: float, ready: bool) -> void:
	if not enabled:
		return
	if not active:
		waiting = maxf(0.0, waiting - delta)
		if waiting > 0.0 or not ready:
			return
		elapsed = 0.0
	elapsed += delta
	if elapsed >= WIND_UP + DURATION:
		_reset()
		waiting = 1.6 if preview else randf_range(8.0, 15.0)
		return
	power = smoothstep(0.0, 0.065, phase) * (1.0 - smoothstep(0.81, 1.0, phase))
	charge = smoothstep(0.0, WIND_UP, elapsed) * (1.0 - smoothstep(0.81, 1.0, phase))
	speed = 1.0 + 2.0 * power
