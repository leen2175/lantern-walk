extends SceneTree
## Run: godot --headless --path . --script res://tests/camera_ending.gd

var failures := 0

const LEVELS := [
	"res://scenes/main.tscn",
	"res://scenes/corridor.tscn",
	"res://scenes/shadow_lane.tscn",
	"res://scenes/bamboo_grove.tscn",
	"res://scenes/rockery.tscn",
	"res://scenes/lotus_pond.tscn",
]


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, clue: String) -> void:
	if not condition:
		failures += 1
		push_error(clue)


func run_frames(count: int) -> void:
	for i in count:
		await physics_frame


func ground_bounds(ground: Polygon2D) -> Rect2:
	var xf := ground.global_transform
	var first: Vector2 = xf * ground.polygon[0]
	var bounds := Rect2(first, Vector2.ZERO)
	for point in ground.polygon:
		bounds = bounds.expand(xf * point)
	return bounds


func camera_view(cam: Camera2D) -> Rect2:
	var view := cam.get_viewport_rect().size
	var center := cam.get_screen_center_position()
	return Rect2(center - view * 0.5, view)


func check_camera_limits(path: String) -> void:
	check(change_scene_to_file(path) == OK, "%s could not open" % path)
	await scene_changed
	await run_frames(8)
	var p: CharacterBody2D = current_scene.get_node("Player")
	var cam: Camera2D = p.get_node("Camera2D")
	var ground: Polygon2D = current_scene.get_node("Courtyard/Ground")
	var bounds := ground_bounds(ground)
	check(cam.limit_left == floori(bounds.position.x), "%s camera left limit should match the ground" % path)
	check(cam.limit_top == floori(bounds.position.y), "%s camera top limit should match the ground" % path)
	check(cam.limit_right == ceili(bounds.end.x), "%s camera right limit should match the ground" % path)
	check(cam.limit_bottom == ceili(bounds.end.y), "%s camera bottom limit should match the ground" % path)

	var view_size := cam.get_viewport_rect().size
	var inside := bounds.get_center()
	p.position = inside
	await run_frames(40)
	var center := cam.get_screen_center_position()
	if bounds.size.x > view_size.x + 1.0:
		check(absf(center.x - p.global_position.x) < 24.0, "%s camera should still follow the player horizontally" % path)
	else:
		check(absf(center.x - bounds.get_center().x) < 4.0, "%s narrow courtyard should keep the camera centered horizontally" % path)
	if bounds.size.y > view_size.y + 1.0:
		check(absf(center.y - p.global_position.y) < 24.0, "%s camera should still follow the player vertically" % path)
	else:
		check(absf(center.y - bounds.get_center().y) < 4.0, "%s short courtyard should keep the camera centered vertically" % path)

	var south := Vector2(inside.x, bounds.end.y - 36.0)
	p.position = south
	await run_frames(50)
	center = cam.get_screen_center_position()
	if bounds.size.y > view_size.y + 1.0:
		check(center.y <= bounds.end.y - view_size.y * 0.5 + 3.0, "%s south edge should not pull the camera past the ground" % path)
		var view := camera_view(cam)
		check(view.end.y <= bounds.end.y + 3.0, "%s south edge should not show a large black margin" % path)
	else:
		check(absf(center.y - bounds.get_center().y) < 4.0, "%s short courtyard should keep the camera centered vertically" % path)


func _run() -> void:
	for path in LEVELS:
		await check_camera_limits(path)

	check(change_scene_to_file("res://scenes/lotus_pond.tscn") == OK, "lotus pond could not open for the ending")
	await scene_changed
	await run_frames(6)
	var p: CharacterBody2D = current_scene.get_node("Player")
	p.pick_up_key()
	p.position = Vector2(-160, 388)
	await run_frames(12)
	var msg: Control = current_scene.get_node("%Message")
	var restart: Label = current_scene.get_node("%Restart")
	check(msg.visible, "ending card should appear")
	check(restart.visible and restart.text == "重新开始", "ending should show restart")
	for character in restart.text + current_scene.get_node("%Label").text:
		check(restart.get_theme_font("font").has_char(character.unicode_at(0)), "missing ending glyph: %s" % character)
	var locked := p.position
	Input.action_press("move_up")
	await run_frames(20)
	Input.action_release("move_up")
	check(p.position == locked, "ending should lock movement until restart")

	var accept := InputEventAction.new()
	accept.action = "ui_accept"
	accept.pressed = true
	root.push_input(accept)
	await scene_changed
	await run_frames(8)
	check(current_scene.scene_file_path == "res://scenes/main.tscn", "restart should return to the first courtyard")
	p = current_scene.get_node("Player")
	check(not p.get("has_key"), "restart should clear the key")
	check(not current_scene.get_node("%Message").visible, "restart should hide the ending card")
	var start := p.position
	Input.action_press("move_left")
	await run_frames(18)
	Input.action_release("move_left")
	check(p.position.x < start.x - 8.0, "restart should unlock movement")

	print("Camera and ending: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
