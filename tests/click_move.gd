extends SceneTree
## Run: godot --headless --path . --script res://tests/click_move.gd

var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, clue: String) -> void:
	if not condition:
		failures += 1
		push_error(clue)


func run_frames(count: int) -> void:
	for i in count:
		await physics_frame


func wait_camera(p: CharacterBody2D) -> void:
	var cam: Camera2D = p.get_node("Camera2D")
	for i in 90:
		await process_frame
		if cam.get_screen_center_position().distance_to(p.global_position) < 3.0:
			return


func click_world(world: Vector2) -> void:
	var screen: Vector2 = current_scene.get_viewport().get_canvas_transform() * world
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = screen
	press.global_position = screen
	root.push_input(press, true)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = screen
	release.global_position = screen
	root.push_input(release, true)


func wait_until_idle(p: CharacterBody2D, frames: int) -> void:
	var last := p.position
	var still := 0
	for i in frames:
		await physics_frame
		if p.position.distance_to(last) < 0.4 and p.velocity.length() < 1.0:
			still += 1
			if still >= 8:
				return
		else:
			still = 0
		last = p.position


func walk_click(p: CharacterBody2D, goal: Vector2, frames: int) -> void:
	await wait_camera(p)
	click_world(goal)
	await wait_until_idle(p, frames)


func _run() -> void:
	check(change_scene_to_file("res://scenes/main.tscn") == OK, "main could not open")
	await scene_changed
	await run_frames(8)
	var p: CharacterBody2D = current_scene.get_node("Player")
	check(p.position.distance_to(Vector2(0, 190)) < 2.0, "stage 1 spawn changed")

	await walk_click(p, Vector2(50, 190), 180)
	check(p.position.distance_to(Vector2(50, 190)) <= 12.0, "click should walk to an open point")
	check(not p.get_node("Body").flip_h, "clicking to the right should face right")
	await walk_click(p, Vector2(-40, 190), 180)
	check(p.position.distance_to(Vector2(-40, 190)) <= 12.0, "click to the left should reach an open point")
	check(p.get_node("Body").flip_h, "clicking to the left should face left")

	p.position = Vector2(0, 190)
	p.velocity = Vector2.ZERO
	await run_frames(8)
	var max_x := 0.0
	await wait_camera(p)
	click_world(Vector2(0, -160))
	for i in 420:
		await physics_frame
		max_x = maxf(max_x, absf(p.position.x))
		if p.position.distance_to(Vector2(0, -160)) <= 16.0 and p.velocity.length() < 1.0:
			break
	check(p.position.distance_to(Vector2(0, -160)) <= 16.0, "click behind the hall should still arrive")
	check(max_x > 70.0, "click behind the hall should route around it")

	p.position = Vector2(0, 190)
	p.velocity = Vector2.ZERO
	await run_frames(8)
	await wait_camera(p)
	click_world(Vector2(0, 420))
	await wait_until_idle(p, 240)
	var stuck_pos := p.position
	await run_frames(30)
	check(p.position.distance_to(stuck_pos) < 2.0, "unreachable click must not keep pushing")
	check(p.velocity.length() < 1.0, "unreachable click must stop")
	check(p.position.y < 250.0, "unreachable click should stay inside the south wall")

	p.position = Vector2(0, 190)
	p.velocity = Vector2.ZERO
	await run_frames(8)
	await wait_camera(p)
	click_world(Vector2(50, 190))
	await run_frames(8)
	check(p.position.x > 4.0, "click walk should start before keyboard takeover")
	Input.action_press("move_left")
	await run_frames(20)
	var after_left := p.position
	await run_frames(12)
	check(p.position.x < after_left.x - 8.0, "keyboard should take over click movement")
	Input.action_release("move_left")
	await run_frames(10)
	var stopped := p.position
	await run_frames(20)
	check(p.position.distance_to(stopped) < 2.0, "releasing keyboard should not resume the click path")

	var stick = current_scene.get_node("UI/TouchMove")
	stick.show()
	await run_frames(2)
	p.position = Vector2(0, 190)
	p.velocity = Vector2.ZERO
	await run_frames(4)
	var before_stick := p.position
	var press := InputEventScreenTouch.new()
	press.index = 3
	press.pressed = true
	press.position = stick.position + Vector2(50, 0)
	root.push_input(press, true)
	await run_frames(10)
	check(p.position.x > before_stick.x + 8.0, "touch joystick should still move the player")
	press.pressed = false
	root.push_input(press, true)
	await run_frames(4)

	p.position = Vector2(0, 190)
	p.velocity = Vector2.ZERO
	await run_frames(4)
	await wait_camera(p)
	click_world(Vector2(50, 190))
	await run_frames(6)
	press.pressed = true
	press.position = stick.position + Vector2(-50, 0)
	root.push_input(press, true)
	await run_frames(16)
	check(p.position.x < 40.0, "joystick should take over a click destination")
	press.pressed = false
	root.push_input(press, true)
	await run_frames(8)

	p.position = Vector2(0, 190)
	p.velocity = Vector2.ZERO
	await run_frames(4)
	var idle := p.position
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = stick.position
	mouse.global_position = stick.position
	root.push_input(mouse, true)
	await run_frames(12)
	check(p.position.distance_to(idle) < 3.0, "clicking the joystick must not set a walk destination")
	mouse.pressed = false
	root.push_input(mouse, true)
	await run_frames(2)
	stick.hide()

	var levels := [
		["res://scenes/corridor.tscn", Vector2(0, 233), Vector2(40, 233)],
		["res://scenes/shadow_lane.tscn", Vector2(0, 190), Vector2(50, 190)],
		["res://scenes/bamboo_grove.tscn", Vector2(470, -60), Vector2(420, -60)],
		["res://scenes/rockery.tscn", Vector2(500, -36), Vector2(450, -36)],
		["res://scenes/lotus_pond.tscn", Vector2(500, 20), Vector2(450, 20)],
	]
	for level in levels:
		check(change_scene_to_file(level[0]) == OK, "could not open %s" % level[0])
		await scene_changed
		await run_frames(8)
		p = current_scene.get_node("Player")
		await walk_click(p, level[2], 180)
		check(p.position.distance_to(level[2]) <= 16.0, "%s click movement should reach a nearby point" % level[0])

	print("Click-move test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
