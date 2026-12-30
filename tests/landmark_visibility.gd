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

func stand_at(p: CharacterBody2D, pos: Vector2) -> void:
	p.position = pos
	await run_frames(6)
	p.position = pos
	await run_frames(2)

func silhouette_of(p: CharacterBody2D) -> Sprite2D:
	return p.get_node_or_null("Silhouette") as Sprite2D

func check_in_front(p: CharacterBody2D, visual_path: String, label: String) -> void:
	var visual: Sprite2D = current_scene.get_node(visual_path)
	var body: Sprite2D = p.get_node("Body")
	var shade := silhouette_of(p)
	check(visual.z_index >= 2, "%s should keep its elevated landmark z" % label)
	check(p.z_index > visual.z_index, "%s should draw the player in front of the building" % label)
	check(body.visible, "%s should keep the player fully visible in front" % label)
	check(shade == null or not shade.visible, "%s should not show a silhouette in front" % label)

func check_behind(p: CharacterBody2D, visual_path: String, label: String) -> void:
	var visual: Sprite2D = current_scene.get_node(visual_path)
	var body: Sprite2D = p.get_node("Body")
	var shade := silhouette_of(p)
	check(visual.z_index >= 2, "%s should occlude from an elevated landmark z" % label)
	check(p.z_index < visual.z_index, "%s should draw the building over the player behind it" % label)
	check(not body.visible, "%s should hide the player body behind the building" % label)
	check(shade != null and shade.visible, "%s should show a faint silhouette where the player is hidden" % label)
	if shade:
		check(shade.material is ShaderMaterial, "%s silhouette should stay a faint pale outline" % label)
		check(shade.z_index > visual.z_index, "%s silhouette should draw above the building" % label)

func _run() -> void:
	var p := await load_level("res://scenes/bamboo_grove.tscn")
	await stand_at(p, Vector2(-560, -269))
	check_in_front(p, "Courtyard/YueyangTowerVisual", "岳阳楼")
	await stand_at(p, Vector2(-560, -368))
	check_behind(p, "Courtyard/YueyangTowerVisual", "岳阳楼")

	p = await load_level("res://scenes/rockery.tscn")
	await stand_at(p, Vector2(0, 362))
	check_in_front(p, "Courtyard/JianshanTowerVisual", "见山楼")
	await stand_at(p, Vector2(0, 262))
	check_behind(p, "Courtyard/JianshanTowerVisual", "见山楼")

	p = await load_level("res://scenes/lotus_pond.tscn")
	await stand_at(p, Vector2(100, 342))
	check_in_front(p, "Courtyard/YuanxiangHallVisual", "远香堂")
	await stand_at(p, Vector2(100, 248))
	check_behind(p, "Courtyard/YuanxiangHallVisual", "远香堂")

	p = await load_level("res://scenes/main.tscn")
	await stand_at(p, Vector2(0, 52))
	check_in_front(p, "Courtyard/QinianHallVisual", "祈年殿")
	await stand_at(p, Vector2(0, -120))
	check_behind(p, "Courtyard/QinianHallVisual", "祈年殿")
	await stand_at(p, Vector2(232, -276))
	check_behind(p, "Courtyard/NorthEastPavilionVisual", "庭院小亭")

	p = await load_level("res://scenes/corridor.tscn")
	await stand_at(p, Vector2(-248, 214))
	check_in_front(p, "Courtyard/StonePavilionVisual", "回廊石亭")
	await stand_at(p, Vector2(-248, 154))
	check_behind(p, "Courtyard/StonePavilionVisual", "回廊石亭")
	await stand_at(p, Vector2(52, 8))
	var paifang: Sprite2D = current_scene.get_node("Courtyard/PaifangVisual")
	check(paifang.z_index < 2, "牌坊 should stay a walk-through archway")
	check(p.get_node("Body").visible, "牌坊 should keep the player readable")

	p = await load_level("res://scenes/shadow_lane.tscn")
	await stand_at(p, Vector2(-536, 204))
	check_in_front(p, "Courtyard/LakePavilionVisual", "湖心亭")
	await stand_at(p, Vector2(-536, 118))
	check_behind(p, "Courtyard/LakePavilionVisual", "湖心亭")

	print("Landmark visibility: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
