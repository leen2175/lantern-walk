extends SceneTree
## Run: godot --headless --path . --script res://tests/shadow_pass.gd

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, clue: String) -> void:
	if not condition:
		failures += 1
		push_error(clue)


func load_level(path: String) -> void:
	check(change_scene_to_file(path) == OK, "%s could not open" % path)
	await scene_changed
	for i in 4:
		await process_frame


func occluder_points(path: String) -> int:
	var occ := current_scene.get_node_or_null(path) as LightOccluder2D
	if occ == null or occ.occluder == null:
		return 0
	return occ.occluder.polygon.size()


func water_blocks(path: String) -> bool:
	var occ := current_scene.get_node_or_null(path) as LightOccluder2D
	return occ != null and occ.occluder != null and occ.occluder.cull_mode == OccluderPolygon2D.CULL_DISABLED


func _run() -> void:
	await load_level("res://scenes/main.tscn")
	check(occluder_points("Courtyard/Obstacles/TaihuWestOccluder") > 4, "courtyard Taihu should be rounded")
	check(occluder_points("Courtyard/Obstacles/GardenStoneSouthOccluder") == 12, "garden stones should keep the stone outline")
	check(occluder_points("Courtyard/Obstacles/TreeOccluder") == 12, "trees should keep the tree outline")
	check(occluder_points("Courtyard/Obstacles/QinianHallOccluder") == 4, "halls should keep a low rectangular foot shadow")

	await load_level("res://scenes/corridor.tscn")
	check(occluder_points("Courtyard/Obstacles/MidTaihuWestOccluder") > 4, "corridor Taihu should be rounded")

	await load_level("res://scenes/shadow_lane.tscn")
	check(occluder_points("Courtyard/PondBody/PondMidOccluder") == 4, "shadow lane pond pieces should occlude")
	check(occluder_points("Courtyard/Obstacles/NorthEastTaihuOccluder") > 4, "shadow lane Taihu should be rounded")
	check(occluder_points("Courtyard/Obstacles/YardBambooOccluder") == 8, "shadow lane bamboo should keep the bamboo outline")

	await load_level("res://scenes/bamboo_grove.tscn")
	check(occluder_points("Courtyard/Obstacles/TaihuPondOccluder") > 4, "bamboo Taihu should be rounded")
	check(occluder_points("Courtyard/PondBody/PondOccluder") == 4, "bamboo pond should occlude")
	check(water_blocks("Courtyard/PondBody/PondOccluder"), "bamboo pond shadow should block from the bank")
	check(occluder_points("Courtyard/StreamBody/StreamWestOccluder") == 4, "bamboo stream west should occlude")
	check(occluder_points("Courtyard/StreamBody/StreamEastOccluder") == 4, "bamboo stream east should occlude")
	check(water_blocks("Courtyard/StreamBody/StreamWestOccluder"), "bamboo stream shadow should block from the bank")
	check(occluder_points("Courtyard/Obstacles/PocketBambooAOccluder") == 8, "bamboo should keep the bamboo outline")

	await load_level("res://scenes/rockery.tscn")
	check(occluder_points("Courtyard/Obstacles/RockeryAOccluder") == 10, "rockery should keep the rockery outline")

	await load_level("res://scenes/lotus_pond.tscn")
	check(occluder_points("Courtyard/Obstacles/PocketTaihuOccluder") > 4, "lotus Taihu should be rounded")
	check(occluder_points("Courtyard/PondBody/PondPolyOccluder") >= 8, "lotus pond polygon should occlude")
	check(water_blocks("Courtyard/PondBody/PondPolyOccluder"), "lotus pond polygon should block the lantern from the bank")
	check(occluder_points("Courtyard/Obstacles/WillowAOccluder") == 11, "willows should keep the willow outline")

	print("Shadow pass: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
