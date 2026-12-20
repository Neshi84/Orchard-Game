extends Node2D

const BELT_SPEED := 112.0

@onready var belt: Polygon2D = $Belt
@onready var exit_point: Marker2D = $Exit

func carry(bottle: Area2D) -> void:
	bottle.input_pickable = false
	var distance := exit_point.global_position.x - bottle.global_position.x
	var duration := absf(distance) / BELT_SPEED
	# The tread, rollers and gears share one travel value in belt texture pixels.
	var texture_travel := distance / belt.global_scale.x
	var ride := create_tween()
	ride.tween_property(bottle, "global_position:x", exit_point.global_position.x, duration)
	ride.parallel().tween_property(belt.material, "shader_parameter/travel", texture_travel, duration).as_relative()
	ride.tween_callback(bottle.drop_into_crate)
