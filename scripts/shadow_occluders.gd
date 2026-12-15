extends Node2D

## Shadows for each rectangular collision on this body, pulled in from the edge.
## Counter-clockwise cull throws the shadow away from the lantern.
const _LIT_RIM := 12.0


func _ready() -> void:
	for child in get_children():
		var shape_node := child as CollisionShape2D
		if shape_node == null:
			continue
		var rect := shape_node.shape as RectangleShape2D
		if rect == null:
			continue
		# In from the collision edge so the sprite's lit face is not inside the shadow.
		var half := rect.size * 0.5 - Vector2(_LIT_RIM, _LIT_RIM)
		half.x = maxf(half.x, 2.0)
		half.y = maxf(half.y, 2.0)
		var polygon := OccluderPolygon2D.new()
		# Clockwise on screen (y grows downward); cull the other winding.
		polygon.polygon = PackedVector2Array([
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(half.x, half.y),
			Vector2(-half.x, half.y),
		])
		polygon.cull_mode = OccluderPolygon2D.CULL_COUNTER_CLOCKWISE
		var occluder := LightOccluder2D.new()
		occluder.name = shape_node.name + "Occluder"
		occluder.position = shape_node.position
		occluder.occluder = polygon
		add_child(occluder)
