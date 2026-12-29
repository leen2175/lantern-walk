extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var stick = current_scene.get_node("UI/TouchMove")
	var player = current_scene.get_node("Player")
	stick.show()
	var start: Vector2 = player.position
	var press := InputEventScreenTouch.new()
	press.index = 3
	press.pressed = true
	press.position = stick.position + Vector2(-44, -44)
	root.push_input(press, true)
	for i in 6:
		await physics_frame
	var moved: bool = player.position.x < start.x and player.position.y < start.y
	var flipped_left: bool = player.get_node("Body").flip_h
	var other := InputEventScreenTouch.new()
	other.index = 4
	other.position = press.position
	root.push_input(other, true)
	await physics_frame
	var active: bool = stick.direction != Vector2.ZERO
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = stick.position + Vector2(50, 0)
	root.push_input(drag, true)
	await physics_frame
	var dragged: bool = stick.direction.x > 0.8 and absf(stick.direction.y) < 0.01
	var flipped_right: bool = not player.get_node("Body").flip_h
	press.pressed = false
	press.canceled = true
	root.push_input(press, true)
	await physics_frame
	var released: bool = stick.direction == Vector2.ZERO
	print("Mobile stick test: ", [moved, active, dragged, released])
	quit(0 if moved and active and dragged and released and flipped_left and flipped_right else 1)
