extends RefCounted

## Each Bee gets its own clock. Keep cosmetic timing independent of orchard randomness.
const LAND_TIME := 0.5
const TAKEOFF_TIME := 0.6
var _random := RandomNumberGenerator.new()
var _wait := _random.randf_range(3.0, 6.0)
var _remaining := 0.0
var _lift := 0.0
var _phase := 0.0


func tick(delta: float, arrival: float, working: bool, gesturing: bool) -> float:
	if _lift == 0.0:
		_wait -= delta
		if _wait > 0.0 or working or gesturing or arrival < 1.5:
			return 0.0
		_remaining = _random.randf_range(2.1, 3.2)
		_phase = 0.0

	_remaining -= delta
	if working or arrival <= LAND_TIME:
		_remaining = 0.0
	if _remaining > 0.0:
		_lift = move_toward(_lift, 1.0, delta / TAKEOFF_TIME)
	else:
		# A new target can appear within arm's reach while hovering.
		# Settle during the windup, before even the shaker makes contact.
		_lift = move_toward(_lift, 0.0, delta / (0.22 if working else LAND_TIME))
		if _lift == 0.0:
			_wait = _random.randf_range(8.0, 14.0)
	_phase += delta * TAU * 1.25
	return smoothstep(0.0, 1.0, _lift) * (78.0 + 6.0 * sin(_phase))
