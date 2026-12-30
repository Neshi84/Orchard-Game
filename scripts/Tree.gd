extends Node2D

## Node hierarchy expected:
##   Tree (Node2D)
##   ├── Sprite2D              (the tree trunk/canopy art)
##   └── SpawnPoints (Node2D)  -- container
##       ├── Marker2D          -- one per spot fruit can grow, place among branches
##       ├── Marker2D
##       └── ...

signal fruit_collected(fruit)

const SAPLING = preload("res://assets/sapling.png")
const SHADE = preload("res://assets/ground_shadow.tres")
const GROW_SECONDS := 30.0
const GROUND_Y := 964.0
const BOOST_SECONDS := 30.0
var sapling_kind: StringName
var sunburst := false
var fertilizer_left := 0.0
var _until_fruit := 0.0
var _growth: Tween

@export var fruit_scene: PackedScene
@export var max_fruits: int = 5
@export var spawn_interval_min: float = 3.0
@export var spawn_interval_max: float = 6.0

var active_fruits: Array = []
var spawn_points: Array = []
var accept_fruit: Callable

func _ready() -> void:
	if sunburst:
		$Sprite2D.self_modulate = Color(1.65, 0.93, 0.43)
		spawn_interval_min /= 1.5
		spawn_interval_max /= 1.5
	if has_node("SpawnPoints"):
		spawn_points = get_node("SpawnPoints").get_children()
	if sapling_kind != &"":
		await _grow_sapling()
	_until_fruit = randf_range(spawn_interval_min, spawn_interval_max)

func _draw() -> void:
	var roots := to_local(Vector2(global_position.x, GROUND_Y))
	var radius := Vector2(78, 13) if sapling_kind != &"" else Vector2(276, 27)
	draw_texture_rect(SHADE, Rect2(roots - radius, radius * 2.0), false)

func _grow_sapling() -> void:
	var crown: Sprite2D = $Sprite2D
	var original := crown.transform
	var roots := to_local(Vector2(global_position.x, GROUND_Y))
	crown.hide()
	var shoot := Sprite2D.new()
	shoot.texture = SAPLING
	shoot.self_modulate = $Sprite2D.self_modulate
	shoot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shoot.position = roots
	shoot.offset.y = -SAPLING.get_height() * 0.44
	shoot.scale = Vector2.ONE * 0.16
	add_child(shoot)
	var tag := preload("res://scripts/FruitLabel.gd").new()
	tag.size = Vector2(84, 76)
	tag.position = roots + Vector2(25, -84)
	add_child(tag)
	tag.set_fruit(sapling_kind)
	var growth := create_tween().set_trans(Tween.TRANS_SINE)
	_growth = growth
	growth.tween_property(shoot, "scale", Vector2.ONE * 0.36, GROW_SECONDS * 0.55)
	growth.tween_callback(crown.show)
	growth.tween_callback(tag.queue_free)
	growth.tween_method(func(t: float):
		var size := lerpf(0.48, 1.0, t)
		crown.scale = original.get_scale() * size
		crown.position = roots.lerp(original.origin, size)
		crown.modulate.a = minf(t * 6.0, 1.0)
		shoot.modulate.a = 1.0 - crown.modulate.a
	, 0.0, 1.0, GROW_SECONDS * 0.45)
	await growth.finished
	_growth = null
	shoot.queue_free()
	sapling_kind = &""
	queue_redraw()

func fertilize() -> bool:
	if sapling_kind != &"" or fertilizer_left > 0.0:
		return false
	fertilizer_left = BOOST_SECONDS
	return true

func _process(delta: float) -> void:
	if sapling_kind != &"":
		return
	# Advance the current growth interval twice as fast while fertilized.
	var boosted := minf(delta, fertilizer_left)
	fertilizer_left -= boosted
	_until_fruit -= delta + boosted
	if _until_fruit <= 0.0:
		_try_spawn_fruit()
		_until_fruit = randf_range(spawn_interval_min, spawn_interval_max)

func _try_spawn_fruit() -> void:
	if not fruit_scene or spawn_points.is_empty():
		return
	if active_fruits.size() >= max_fruits:
		return

	var free_points: Array = spawn_points.filter(func(p): return not p.has_meta("occupied"))
	if free_points.is_empty():
		return

	var point = free_points[randi() % free_points.size()]
	point.set_meta("occupied", true)
	_spawn_fruit_at(point.global_position, point)

func drop_fruit(world_position: Vector2) -> void:
	_spawn_fruit_at(world_position)

func _spawn_fruit_at(world_position: Vector2, point: Node2D = null, saved := {}) -> void:
	var fruit = fruit_scene.instantiate()
	fruit.resume_state = saved
	fruit.accept_collection = accept_fruit
	fruit.drop_handler = drop_fruit
	fruit.position = to_local(world_position)
	fruit.spawn_point = point
	fruit.dropped_from_cargo = point == null
	active_fruits.append(fruit)

	fruit.fell.connect(_release_spawn_point.bind(fruit))
	fruit.picked.connect(_release_spawn_point.bind(fruit))
	fruit.rotted_away.connect(_on_fruit_gone.bind(fruit))
	fruit.eaten.connect(_on_fruit_gone.bind(fruit))
	fruit.carried.connect(_on_fruit_carried.bind(fruit))
	fruit.collected.connect(_on_fruit_collected)
	add_child(fruit)

func snapshot(hopper_stock: Variant = null) -> Dictionary:
	var fruits := []
	for fruit in active_fruits:
		# The pickup animation can still be using a detached fruit. Credit
		# it once in the saved hopper instead of spawning it again on load.
		if hopper_stock != null and fruit.state == fruit.State.PICKED:
			hopper_stock[fruit.fruit_kind] += 1
			continue
		fruits.append(fruit.snapshot())
	return {"x": position.x, "kind": get_meta("variety"), "young": sapling_kind,
		"rare": sunburst, "growth": _growth.get_total_elapsed_time() if _growth else 0.0,
		"boost": fertilizer_left, "next": _until_fruit, "fruit": fruits}

func restore(data: Dictionary) -> void:
	fertilizer_left = data.boost
	_until_fruit = data.next
	if _growth:
		_growth.custom_step(minf(data.growth, GROW_SECONDS - 0.001))
	for entry in data.fruit:
		var point: Node2D
		var at: Vector2 = entry.at
		if entry.point >= 0:
			point = spawn_points[entry.point]
			point.set_meta("occupied", true)
			at.x += position.x - data.x
		_spawn_fruit_at(at, point, entry)

func get_fallen_fruits() -> Array:
	return active_fruits.filter(func(fruit): return fruit.is_on_ground())

func rattle(rate: float) -> void:
	# Rock the crown around its roots without displacing the fallen fruit.
	var crown: Sprite2D = $Sprite2D
	var roots := to_local(Vector2(global_position.x, GROUND_Y))
	var base := crown.transform
	var motion := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_speed_scale(rate)
	motion.tween_method(func(t: float):
		var angle := 0.065 * sin(8.0 * PI * t) * sin(PI * t)
		crown.transform = Transform2D(angle, roots - roots.rotated(angle)) * base
	, 0.0, 1.0, 0.68)
	motion.tween_callback(func(): crown.transform = base)

func _on_fruit_carried(fruit) -> void:
	_release_spawn_point(fruit)
	_on_fruit_gone(fruit)

func _release_spawn_point(fruit) -> void:
	if fruit.spawn_point:
		fruit.spawn_point.remove_meta("occupied")
		fruit.spawn_point = null

func _on_fruit_gone(fruit) -> void:
	active_fruits.erase(fruit)

func _on_fruit_collected(fruit) -> void:
	_on_fruit_gone(fruit)
	fruit_collected.emit(fruit)
