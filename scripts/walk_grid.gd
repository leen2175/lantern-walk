extends RefCounted

## Shared walk grid for click-to-move. Built from StaticBody2D collision in the current level.

const CELL := 8.0
const ARRIVE := 6.0

var astar := AStarGrid2D.new()
var _player: CharacterBody2D
var _shape: Shape2D
var _exclude: Array[RID] = []
var _mask := 1
var ready := false


func build(player: CharacterBody2D) -> void:
	ready = false
	_player = player
	var body := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body == null or body.shape == null:
		return
	_shape = body.shape
	_exclude = [player.get_rid()]
	_mask = player.collision_mask
	var bounds := _obstacle_bounds(player.get_tree().current_scene)
	if bounds.size == Vector2.ZERO:
		return
	bounds = bounds.grow(CELL * 2.0)
	var origin := Vector2(floorf(bounds.position.x / CELL) * CELL, floorf(bounds.position.y / CELL) * CELL)
	var cols := int(ceilf(bounds.size.x / CELL)) + 1
	var rows := int(ceilf(bounds.size.y / CELL)) + 1
	astar.region = Rect2i(0, 0, cols, rows)
	astar.cell_size = Vector2(CELL, CELL)
	astar.offset = origin + Vector2(CELL, CELL) * 0.5
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	var space := player.get_world_2d().direct_space_state
	for y in rows:
		for x in cols:
			var id := Vector2i(x, y)
			if _blocked(space, astar.get_point_position(id)):
				astar.set_point_solid(id)
	ready = true


func path_toward(from: Vector2, click: Vector2) -> PackedVector2Array:
	var empty := PackedVector2Array()
	if not ready:
		return empty
	var start := _nearest_open(from, from)
	if start.x < 0:
		return empty
	var goal := _nearest_open(click, click)
	if goal.x < 0:
		return empty
	if not _reachable(start, goal):
		goal = _nearest_reachable(start, click)
		if goal.x < 0:
			return empty
	var path := astar.get_point_path(start, goal)
	if path.is_empty():
		return empty
	# Finish on the click itself when that spot is standable.
	if _player and not _blocked(_player.get_world_2d().direct_space_state, click) and path[path.size() - 1].distance_to(click) > 1.0:
		path.append(click)
	return path


func _reachable(start: Vector2i, goal: Vector2i) -> bool:
	return start == goal or not astar.get_id_path(start, goal).is_empty()


func _nearest_reachable(start: Vector2i, click: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		var d := astar.get_point_position(cur).distance_squared_to(click)
		if d < best_d:
			best_d = d
			best = cur
		for step in dirs:
			var nxt: Vector2i = cur + step
			if seen.has(nxt) or not astar.is_in_boundsv(nxt) or astar.is_point_solid(nxt):
				continue
			if step.x != 0 and step.y != 0:
				if astar.is_point_solid(Vector2i(cur.x + step.x, cur.y)) or astar.is_point_solid(Vector2i(cur.x, cur.y + step.y)):
					continue
			seen[nxt] = true
			queue.append(nxt)
	return best


func _nearest_open(world: Vector2, prefer: Vector2) -> Vector2i:
	var guess := _world_to_id(world)
	guess.x = clampi(guess.x, astar.region.position.x, astar.region.position.x + astar.region.size.x - 1)
	guess.y = clampi(guess.y, astar.region.position.y, astar.region.position.y + astar.region.size.y - 1)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for radius in 12:
		for y in range(guess.y - radius, guess.y + radius + 1):
			for x in range(guess.x - radius, guess.x + radius + 1):
				if radius > 0 and absi(x - guess.x) != radius and absi(y - guess.y) != radius:
					continue
				var id := Vector2i(x, y)
				if not astar.is_in_boundsv(id) or astar.is_point_solid(id):
					continue
				var d := astar.get_point_position(id).distance_squared_to(prefer)
				if d < best_d:
					best_d = d
					best = id
		if best.x >= 0:
			return best
	# Click landed far outside the local search; pick the closest open cell on the grid.
	for y in astar.region.size.y:
		for x in astar.region.size.x:
			var id := Vector2i(x, y)
			if astar.is_point_solid(id):
				continue
			var d := astar.get_point_position(id).distance_squared_to(prefer)
			if d < best_d:
				best_d = d
				best = id
	return best


func _world_to_id(world: Vector2) -> Vector2i:
	var local := world - astar.offset + Vector2(CELL, CELL) * 0.5
	return Vector2i(floori(local.x / CELL), floori(local.y / CELL))


func _blocked(space: PhysicsDirectSpaceState2D, pos: Vector2) -> bool:
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = _shape
	params.transform = Transform2D(0.0, pos)
	params.collision_mask = _mask
	params.exclude = _exclude
	params.collide_with_areas = false
	params.collide_with_bodies = true
	return not space.intersect_shape(params, 1).is_empty()


func _obstacle_bounds(root: Node) -> Rect2:
	var bounds := Rect2()
	var started := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is CollisionShape2D:
			var shape_node := node as CollisionShape2D
			if shape_node.disabled or shape_node.shape == null:
				continue
			if not (shape_node.get_parent() is StaticBody2D):
				continue
			var rect := _shape_bounds(shape_node)
			bounds = rect if not started else bounds.merge(rect)
			started = true
		elif node is CollisionPolygon2D:
			var poly := node as CollisionPolygon2D
			if poly.disabled or poly.polygon.is_empty():
				continue
			if not (poly.get_parent() is StaticBody2D):
				continue
			var rect := _poly_bounds(poly)
			bounds = rect if not started else bounds.merge(rect)
			started = true
	return bounds


func _shape_bounds(shape_node: CollisionShape2D) -> Rect2:
	var rect := shape_node.shape as RectangleShape2D
	var half := Vector2(8, 8)
	if rect:
		half = rect.size * 0.5
	var xf := shape_node.global_transform
	var corners := [
		xf * Vector2(-half.x, -half.y),
		xf * Vector2(half.x, -half.y),
		xf * Vector2(half.x, half.y),
		xf * Vector2(-half.x, half.y),
	]
	var bounds := Rect2(corners[0], Vector2.ZERO)
	for i in range(1, 4):
		bounds = bounds.expand(corners[i])
	return bounds


func _poly_bounds(poly: CollisionPolygon2D) -> Rect2:
	var bounds := Rect2(poly.global_transform * poly.polygon[0], Vector2.ZERO)
	for i in range(1, poly.polygon.size()):
		bounds = bounds.expand(poly.global_transform * poly.polygon[i])
	return bounds
