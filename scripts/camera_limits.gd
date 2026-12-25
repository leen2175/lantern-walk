extends Camera2D

## Keep the follow camera inside the courtyard ground so wall edges do not frame empty black.


func _ready() -> void:
	apply_ground_limits()


func apply_ground_limits() -> void:
	var courtyard := get_parent().get_parent() if get_parent() else null
	var ground := courtyard.get_node_or_null("Courtyard/Ground") as Polygon2D if courtyard else null
	if ground == null or ground.polygon.is_empty():
		return
	var bounds := _ground_bounds(ground)
	limit_left = floori(bounds.position.x)
	limit_top = floori(bounds.position.y)
	limit_right = ceili(bounds.end.x)
	limit_bottom = ceili(bounds.end.y)
	limit_smoothed = true
	reset_smoothing()


func _ground_bounds(ground: Polygon2D) -> Rect2:
	var xf := ground.global_transform
	var first: Vector2 = xf * ground.polygon[0]
	var bounds := Rect2(first, Vector2.ZERO)
	for point in ground.polygon:
		bounds = bounds.expand(xf * point)
	return bounds
