extends Node2D

## Only scenery and artwork nodes live here. No world, orders or harvest tasks.
const RIVET = preload("res://scenes/Rivet.tscn")
const APPLE = preload("res://assets/apple.png")
const GEAR = preload("res://scripts/assembly/PartArt.gd")
var _trees: Array[Sprite2D] = []
var _leaves: Array[Polygon2D] = []
var _clock := 0.0
var _walker: Node2D
var _wheel: Sprite2D
var _pinion: Sprite2D

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var valley := _sprite(self, preload("res://assets/winding_river.png"), Vector2(960,540), 1)
	valley.scale = Vector2(2.651934,1.5103)
	var path := ColorRect.new()
	path.position = Vector2(-1920,920)
	path.size = Vector2(5760,160)
	path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://assets/orchard_path.gdshader")
	ground.set_shader_parameter("atlas", preload("res://assets/orchard_path.png"))
	path.material = ground
	add_child(path)
	_tree(50, preload("res://assets/plum_tree.png"), preload("res://assets/plum.png"), 550)
	_tree(1770, preload("res://assets/pear_tree.png"), preload("res://assets/pear.png"), 603)
	_tree(897, preload("res://assets/plum_tree.png"), preload("res://assets/plum.png"), 514)
	var tree := _tree(1300, preload("res://assets/tree.png"), APPLE, 672)
	var apple := _sprite(tree, APPLE, Vector2(-144,-331), 0.235)
	# A small mechanical work stand beside the path.
	_sprite(self, preload("res://assets/barrel_platform.png"), Vector2(1820,852), 0.224)
	_wheel = _sprite(self, GEAR.gear(), Vector2(1790,757), 0.32)
	_pinion = _sprite(self, GEAR.gear(), Vector2(1856,776), 0.19)
	var picker := _robot(Vector2(1000,985), ["claw","bucket"], "clockwork", Color.TRANSPARENT)
	_walker = _robot(Vector2(1430,1008), ["tracks","twin"], "signal", Color("#19afb1"))
	_pick(picker, apple)
	_sprite(self, preload("res://assets/bottle_crate.png"), Vector2(1816,950), 0.18)
	for i in 6:
		_sprite(self, APPLE, Vector2(1746 + (i%4)*46 + (24 if i>3 else 0), 919-26*(i/4)), 0.19)
	_sprite(self, preload("res://assets/bottle_crate.png"), Vector2(1816,970), 0.18)
	for i in 5:
		var leaf := Polygon2D.new()
		leaf.polygon = PackedVector2Array([Vector2(-14,0),Vector2(-5,-6),Vector2(4,-6),Vector2(14,0),Vector2(4,6),Vector2(-6,5)])
		leaf.color = Color("#c3db46") if i%2 else Color("#edb638")
		add_child(leaf)
		_leaves.append(leaf)

func _sprite(parent: Node, texture: Texture2D, at: Vector2, factor: float) -> Sprite2D:
	var item := Sprite2D.new()
	item.texture = texture
	item.position = at
	item.scale = Vector2.ONE * factor
	parent.add_child(item)
	return item

func _tree(x: float, texture: Texture2D, fruit: Texture2D, height: float) -> Sprite2D:
	var tree := _sprite(self, texture, Vector2(x,955), height/texture.get_height())
	tree.offset.y = -texture.get_height()/2.0
	_trees.append(tree)
	for p in [Vector2(-0.22,-0.69),Vector2(0.08,-0.83),Vector2(0.24,-0.61),Vector2(0,-0.58)]:
		_sprite(tree, fruit, p * texture.get_size(), 0.092 * texture.get_height()/fruit.get_height())
	return tree

func _robot(at: Vector2, parts: Array, head: String, paint: Color) -> Node2D:
	# Detach the presentation rig before entering the tree, so AI never starts.
	var shell := RIVET.instantiate()
	var art = shell.get_node("Artwork")
	shell.remove_child(art)
	shell.free()
	add_child(art)
	art.position = at
	art.scale = Vector2.ONE * 1.46
	art.configure(parts, paint)
	art.mount(preload("res://scripts/robots/PickingClaw.gd") if "claw" in parts else null, "bucket" in parts)
	art.head.style = head
	return art

func _pick(art, fruit: Sprite2D) -> void:
	var branch := fruit.position
	var original := fruit.scale
	while is_inside_tree():
		await get_tree().create_timer(2.4).timeout
		art.working = true
		await art.reach_for(fruit.global_position)
		await art.stow(fruit)
		art.working = false
		fruit.position = branch
		fruit.rotation = 0
		fruit.scale = Vector2.ONE * 0.001
		await get_tree().create_timer(1.6).timeout
		await create_tween().tween_property(fruit, "scale", original, 1.8).set_trans(Tween.TRANS_SINE).finished

func _physics_process(delta: float) -> void:
	_clock += delta
	for i in _trees.size():
		_trees[i].rotation = 0.012 * sin(_clock * 1.14 + i)
	_wheel.rotation = _clock * 0.53
	_pinion.rotation = -_clock * 0.89
	var x := 1430.0 + 163.0 * sin(_clock * 0.66)
	var travel := x - _walker.position.x
	_walker.position.x = x
	if absf(travel) > 0.04:
		_walker.scale.x = signf(travel) * 1.46
		_walker.walk(absf(travel) / 1.46)
	for i in _leaves.size():
		var t := fposmod(_clock/10.0 + i*0.2, 1.0)
		var leaf := _leaves[i]
		leaf.position = Vector2(817 + i*216 + 130*t + 39*sin(13*t), 512 + 465*t)
		leaf.rotation = 6*t + sin(17*t)
		leaf.modulate.a = smoothstep(0,0.13,t) * (1-smoothstep(0.86,1,t))
