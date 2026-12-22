extends Node2D

signal bag_ready
signal collected(count: int)

const MUD := Color("#843e1c")
const INK := Color("#401e10")
var waiting := 0
var _guaranteed := true
var _splash := 0.0
var _bob: Tween

@onready var bag: TextureButton = $Bag

func _ready() -> void:
	$Pig.returned.connect(_landed)
	bag.pressed.connect(_collect)

func _landed(full: bool) -> void:
	var splash := create_tween()
	splash.tween_method(_spray, 0.0, 1.0, 0.65)
	if not full:
		return
	# Guarantee the first bag and prevent long runs without a reward.
	if not _guaranteed and randf() >= 0.5:
		_guaranteed = true
		return
	_guaranteed = false
	waiting += 1
	_show_bag()
	bag_ready.emit()

func restore_bags(count: int, guaranteed: bool) -> void:
	waiting = count
	_guaranteed = guaranteed
	if waiting:
		_show_bag()

func _show_bag() -> void:
	bag.tooltip_text = "Collect fertilizer × %d" % waiting
	$Bag/Count.text = "×%d" % waiting if waiting > 1 else ""
	if not bag.visible:
		bag.show()
		_bob = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_bob.tween_property(bag, "position:y", -116.0, 0.8)
		_bob.tween_property(bag, "position:y", -106.0, 0.8)

func _collect() -> void:
	if not waiting:
		return
	_bob.kill()
	bag.hide()
	var amount := waiting
	waiting = 0
	collected.emit(amount)

func _spray(progress: float) -> void:
	_splash = progress
	queue_redraw()

func _draw() -> void:
	if _splash <= 0.0 or _splash >= 1.0:
		return
	for i in 18:
		var x := (1 if i % 2 else -1) * (32 + (i * 29) % 35 + (45 + (i * 37) % 55) * _splash)
		var y := -4.0 * _splash * (1.0 - _splash) * (22 + (i * 19) % 70)
		var r := (4 + i % 6) * sin(_splash * PI)
		draw_circle(Vector2(x,y), r, INK, true, -1, true)
		draw_circle(Vector2(x,y), r * 0.75, MUD, true, -1, true)
		draw_circle(Vector2(x,y) - Vector2.ONE * r * 0.32, r * 0.22, Color("#ffb969"))
