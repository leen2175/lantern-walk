extends SceneTree
## Run: godot --headless --path . --script res://tests/landmark_visibility.gd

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

func load_level(path: String) -> CharacterBody2D:
	check(change_scene_to_file(path) == OK, "%s could not open" % path)
	await scene_changed
	await run_frames(6)
	return current_scene.get_node("Player")

func stand_in_front(p: CharacterBody2D, pos: Vector2) -> void:
	p.position = pos
	await run_frames(6)
	p.position = pos
	await run_frames(2)

func check_in_front(p: CharacterBody2D, visual_path: String, label: String) -> void:
	var visual: Sprite2D = current_scene.get_node(visual_path)
	check(visual.z_index >= 2, "%s should keep its elevated landmark z" % label)
	check(p.z_index > visual.z_index, "%s should draw the player in front of the building" % label)

func _run() -> void:
	var p := await load_level("res://scenes/bamboo_grove.tscn")
	await stand_in_front(p, Vector2(-560, -269))
	check_in_front(p, "Courtyard/YueyangTowerVisual", "岳阳楼")

	p = await load_level("res://scenes/rockery.tscn")
	await stand_in_front(p, Vector2(0, 362))
	check_in_front(p, "Courtyard/JianshanTowerVisual", "见山楼")

	p = await load_level("res://scenes/lotus_pond.tscn")
	await stand_in_front(p, Vector2(100, 342))
	check_in_front(p, "Courtyard/YuanxiangHallVisual", "远香堂")

	p = await load_level("res://scenes/main.tscn")
	await stand_in_front(p, Vector2(0, 52))
	var hall: Sprite2D = current_scene.get_node("Courtyard/QinianHallVisual")
	check(hall.z_index == 0, "祈年殿 should stay on the default z")
	check(p.z_index >= hall.z_index, "祈年殿 should keep the player readable")

	print("Landmark visibility: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
