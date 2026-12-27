extends RefCounted

## Alternate between waving and napping while the robot is free.
enum { GREET, REST }

var gesture := -1
var progress := 0.0
var _random := RandomNumberGenerator.new()
var _next: int
var _wait: float

func _init() -> void:
	_random.randomize()
	_next = _random.randi_range(GREET, REST)
	_wait = _random.randf_range(1.6, 3.6)

func tick(delta: float, available: bool) -> void:
	if not available:
		gesture = -1
		_wait = _random.randf_range(1.8, 3.8) if progress > 0 else maxf(_wait, 1.5)
		progress = 0.0
		return
	if gesture < 0:
		_wait -= delta
		if _wait > 0:
			return
		gesture = _next
		_next = REST if gesture == GREET else GREET
	progress += delta / 1.8
	if progress >= 1.0:
		progress = 0.0
		gesture = -1
		_wait = _random.randf_range(2.7, 5.3)

func amount() -> float:
	return smoothstep(0.0, 0.23, progress) * (1.0 - smoothstep(0.72, 1.0, progress))
