extends Marker2D

## All drives share one axle channel. Seek the clips in either direction without
## integrating elapsed time. The live adapter supplies signed orchard travel.
const GearArt = preload("res://scripts/assembly/GearArt.gd")
const Leg = preload("res://scripts/robots/v2/RobotV2Leg.gd")
const OPTIONS := [&"wheel", &"legs", &"tracks"]
const AXLE_HEIGHT := 21.0
const HALF_BELT := 68.0 + PI * 15.0

var kind := &"wheel"
var lift := Vector2.ZERO
var legs: Array[Leg] = []
var tracks: Array[GearArt] = []


# Reuse Rivet's belt geometry and roll animation with V2's painted brass hubs.
class Treads:
	extends GearArt

	func _draw_wheel(wheel: Node2D, radius: float) -> void:
		var corner := Vector2.ONE * radius
		wheel.draw_circle(Vector2.ZERO, radius, INK, true, -1, true)
		wheel.draw_texture_rect(Leg.HUB, Rect2(-corner, corner * 2), false)


func select(key: StringName) -> void:
	if key == kind or key not in OPTIONS:
		return
	kind = key
	$Wheel.visible = key == &"wheel"
	if key == &"legs" and legs.is_empty():
		for side in [1, -1]:
			var leg := Leg.new()
			leg.position = Vector2(side * 19 - 5, AXLE_HEIGHT)
			leg.modulate = Color("#b3a390") if side == 1 else Color.WHITE
			add_child(leg)
			legs.append(leg)
	if key == &"tracks" and tracks.is_empty():
		for back in [true, false]:
			var belt := Treads.new("tracks")
			belt.position = Vector2(10, -3) if back else Vector2(-6, 3)
			belt.modulate = Color("#89766c") if back else Color("#e3dbd5")
			belt.process_priority = 3
			add_child(belt)
			tracks.append(belt)
	for leg in legs:
		leg.visible = key == &"legs"
	for belt in tracks:
		belt.visible = key == &"tracks"
	lift.y = -18 if key == &"legs" else (-5 if key == &"tracks" else 0)


func pose(chassis: Vector2, distance: float, weight: float) -> void:
	match kind:
		&"legs":
			for i in legs.size():
				var mount := chassis + Vector2(5, -30)
				legs[i].step(mount, fposmod(distance / Leg.STRIDE + i * 0.5, 1.0), weight)
		&"tracks":
			for belt in tracks:
				if not is_equal_approx(belt.travel, distance):
					belt.roll(distance - belt.travel)


func preview_distance(turns: float, carrying: bool) -> float:
	# Each loop ends on a whole number of steps or tread links.
	if kind == &"legs":
		return turns * Leg.STRIDE * (2 if carrying else 1)
	return turns * HALF_BELT
