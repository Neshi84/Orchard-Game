extends TextureButton


## A fox can drop a bottle in front of the crate. GUI input runs before
## Area2D picking, so leave the loose bottle's hit area clear.
func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return false
	var world_point := get_global_transform() * point
	var dock = get_parent().dock
	if dock and dock.crate.get_parent() != dock:
		return false
	for item in owner.get_children():
		if not item.has_meta("stolen_kind") or not item.input_pickable:
			continue
		var hit: CollisionShape2D = item.get_node("CollisionShape2D")
		if hit.shape.get_rect().has_point(hit.to_local(world_point)):
			return false
	return true
