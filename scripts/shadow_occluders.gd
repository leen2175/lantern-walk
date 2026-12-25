extends Node2D

## Shadows from collision footprints. Tree, stone, and Taihu are rounded; walls stay rectangular.
## Water bodies sit beside this node, so pond and stream collision is read from there too.
## Counter-clockwise cull throws the shadow away from the lantern.
const _LIT_RIM := 12.0
const _WATER_RIM := 2.0


func _ready() -> void:
	_occlude_collision_children(self, false)
	# PondBody / StreamBody are siblings of Obstacles, not children of this node.
	if name == "Obstacles":
		_occlude_water_siblings()


func _occlude_water_siblings() -> void:
	var courtyard := get_parent()
	if courtyard == null:
		return
	for sibling in courtyard.get_children():
		var body := sibling as StaticBody2D
		if body == null or body == self:
			continue
		var body_name := String(body.name)
		if body_name.begins_with("Pond") or body_name.begins_with("Stream"):
			_occlude_collision_children(body, true)


func _occlude_collision_children(body: Node2D, water: bool) -> void:
	for child in body.get_children():
		var points := PackedVector2Array()
		var local := Transform2D.IDENTITY
		var child_name := ""
		var shape_node := child as CollisionShape2D
		if shape_node != null:
			if shape_node.disabled:
				continue
			var rect := shape_node.shape as RectangleShape2D
			if rect == null:
				continue
			child_name = String(shape_node.name)
			local = shape_node.transform
			var rounded := PackedVector2Array() if water else _rounded_outline(child_name)
			points = rounded if not rounded.is_empty() else _rect_outline(rect.size, _WATER_RIM if water else _LIT_RIM)
		else:
			var poly_node := child as CollisionPolygon2D
			if poly_node == null or poly_node.disabled:
				continue
			child_name = String(poly_node.name)
			local = poly_node.transform
			points = _polygon_outline(poly_node.polygon, _WATER_RIM if water else 0.0)
		if points.size() < 3:
			continue
		var polygon := OccluderPolygon2D.new()
		polygon.polygon = points if water else _clockwise(points)
		# Props cull the back faces so a closed outline throws shadow away from the lantern.
		# Water keeps both faces: pond polygons need that so the bank lantern is blocked.
		polygon.cull_mode = OccluderPolygon2D.CULL_DISABLED if water else OccluderPolygon2D.CULL_COUNTER_CLOCKWISE
		var occluder := LightOccluder2D.new()
		occluder.name = child_name + "Occluder"
		occluder.transform = local
		occluder.occluder = polygon
		body.add_child(occluder)


func _rect_outline(size: Vector2, rim: float) -> PackedVector2Array:
	# Walls stay rectangular, in from the edge so the lit face survives.
	# Water uses a thin rim: some pond pieces are only 18 px tall.
	var half := size * 0.5 - Vector2(rim, rim)
	half.x = maxf(half.x, 2.0)
	half.y = maxf(half.y, 2.0)
	return PackedVector2Array([
		Vector2(-half.x, -half.y),
		Vector2(half.x, -half.y),
		Vector2(half.x, half.y),
		Vector2(-half.x, half.y),
	])


func _polygon_outline(points: PackedVector2Array, rim: float) -> PackedVector2Array:
	if points.size() < 3 or rim <= 0.0:
		return points
	var center := Vector2.ZERO
	for point in points:
		center += point
	center /= float(points.size())
	var inset := PackedVector2Array()
	for point in points:
		var offset := point - center
		var length := offset.length()
		if length <= rim + 1.0:
			inset.append(point)
		else:
			inset.append(center + offset * ((length - rim) / length))
	return inset


## Match the clockwise-on-screen winding used by wall and prop rectangles.
func _clockwise(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var area := 0.0
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		area += a.x * b.y - b.x * a.y
	if area >= 0.0:
		return points
	var flipped := points.duplicate()
	flipped.reverse()
	return flipped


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
	if "Taihu" in shape_name:
		# Collision is 28×36, taller than the squat garden stone.
		return PackedVector2Array([
			Vector2(11.0, 6.0), Vector2(8.0, 13.0), Vector2(2.0, 16.5),
			Vector2(-4.0, 16.0), Vector2(-10.0, 12.0), Vector2(-12.0, 5.0),
			Vector2(-11.0, -4.0), Vector2(-8.0, -13.0), Vector2(-2.0, -16.5),
			Vector2(5.0, -15.5), Vector2(10.0, -10.0), Vector2(12.0, -2.0),
		])
	if "Rockery" in shape_name:
		return PackedVector2Array([
			Vector2(28.0, 4.0), Vector2(22.0, 16.0), Vector2(8.0, 22.0),
			Vector2(-10.0, 20.0), Vector2(-24.0, 10.0), Vector2(-28.0, -2.0),
			Vector2(-20.0, -16.0), Vector2(-4.0, -22.0), Vector2(14.0, -18.0),
			Vector2(26.0, -6.0),
		])
	return PackedVector2Array()
