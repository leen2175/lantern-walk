extends Node2D

## Shadows for each rectangular collision on this body, same footprint and place.
## Clockwise cull leaves the lantern-facing side lit and casts the shadow outward.


func _ready() -> void:
	for child in get_children():
		var shape_node := child as CollisionShape2D
		if shape_node == null:
			continue
		var rect := shape_node.shape as RectangleShape2D
		if rect == null:
			continue
		var half := rect.size * 0.5
		var polygon := OccluderPolygon2D.new()
		# Clockwise on screen, where y grows downward.
		polygon.polygon = PackedVector2Array([
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(half.x, half.y),
			Vector2(-half.x, half.y),
		])
		polygon.cull_mode = OccluderPolygon2D.CULL_CLOCKWISE
		var occluder := LightOccluder2D.new()
		occluder.name = shape_node.name + "Occluder"
		occluder.position = shape_node.position
		occluder.occluder = polygon
		add_child(occluder)
