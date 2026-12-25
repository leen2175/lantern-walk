extends Node2D

## Shadows from collision footprints. Tree and stone are rounded; walls stay rectangular.
## Counter-clockwise cull throws the shadow away from the lantern.
const _LIT_RIM := 12.0


func _ready() -> void:
	for child in get_children():
		var shape_node := child as CollisionShape2D
		if shape_node == null or shape_node.disabled:
			continue
		var rect := shape_node.shape as RectangleShape2D
		if rect == null:
			continue
		var polygon := OccluderPolygon2D.new()
		# Clockwise on screen (y grows downward); cull the other winding.
		var rounded := _rounded_outline(shape_node.name)
		if rounded.is_empty():
			# Walls stay rectangular, in from the edge so the lit face survives.
			var half := rect.size * 0.5 - Vector2(_LIT_RIM, _LIT_RIM)
			half.x = maxf(half.x, 2.0)
			half.y = maxf(half.y, 2.0)
			rounded = PackedVector2Array([
				Vector2(-half.x, -half.y),
				Vector2(half.x, -half.y),
				Vector2(half.x, half.y),
				Vector2(-half.x, half.y),
			])
		polygon.polygon = rounded
		polygon.cull_mode = OccluderPolygon2D.CULL_COUNTER_CLOCKWISE
		var occluder := LightOccluder2D.new()
		occluder.name = shape_node.name + "Occluder"
		occluder.transform = shape_node.transform
		occluder.occluder = polygon
		add_child(occluder)


## Canopy-and-trunk, and the stone blob. Points are sprite-local and already inset.
func _rounded_outline(shape_name: String) -> PackedVector2Array:
	if "Bamboo" in shape_name:
		return PackedVector2Array([
			Vector2(10.0, -22.0), Vector2(16.0, -8.0), Vector2(14.0, 18.0),
			Vector2(4.0, 26.0), Vector2(-12.0, 22.0), Vector2(-16.0, 4.0),
			Vector2(-14.0, -16.0), Vector2(-4.0, -24.0),
		])
	if "Willow" in shape_name:
		return PackedVector2Array([
			Vector2(18.0, 8.0), Vector2(14.0, 20.0), Vector2(4.0, 28.0),
			Vector2(-6.0, 28.0), Vector2(-16.0, 18.0), Vector2(-20.0, 4.0),
			Vector2(-16.0, -16.0), Vector2(-6.0, -24.0), Vector2(6.0, -24.0),
			Vector2(16.0, -14.0), Vector2(20.0, -2.0),
		])
	if "Tree" in shape_name:
		return PackedVector2Array([
			Vector2(20.5, 5.4), Vector2(16.2, 10.4), Vector2(1.1, 22.0),
			Vector2(-0.4, 22.0), Vector2(-15.5, 9.0), Vector2(-19.1, 4.0),
			Vector2(-19.1, -1.1), Vector2(-11.2, -19.1), Vector2(-6.8, -22.7),
			Vector2(1.1, -22.0), Vector2(11.2, -17.6), Vector2(19.8, -1.1),
		])
	if "Stone" in shape_name:
		return PackedVector2Array([
			Vector2(14.0, 3.2), Vector2(11.2, 6.8), Vector2(4.7, 9.7),
			Vector2(-1.8, 9.7), Vector2(-10.4, 6.1), Vector2(-14.8, 3.2),
			Vector2(-14.8, -0.4), Vector2(-11.9, -7.6), Vector2(-4.7, -9.0),
			Vector2(4.0, -7.6), Vector2(9.0, -6.1), Vector2(11.9, -0.4),
		])
	if "Rockery" in shape_name:
		return PackedVector2Array([
			Vector2(28.0, 4.0), Vector2(22.0, 16.0), Vector2(8.0, 22.0),
			Vector2(-10.0, 20.0), Vector2(-24.0, 10.0), Vector2(-28.0, -2.0),
			Vector2(-20.0, -16.0), Vector2(-4.0, -22.0), Vector2(14.0, -18.0),
			Vector2(26.0, -6.0),
		])
	return PackedVector2Array()
