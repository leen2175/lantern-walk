extends SceneTree
## Run: godot --headless --path . --script res://tests/two_courtyards.gd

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

func walk(action: String, frames: int) -> void:
	Input.action_press(action)
	await run_frames(frames)
	Input.action_release(action)
	await run_frames(3)

func place(p: CharacterBody2D, pos: Vector2) -> void:
	p.position = pos
	await run_frames(5)

func check_intro(number: int, title: String, theme: String) -> void:
	var intro: Control = current_scene.get_node("UI/LevelIntro")
	var heading: Label = intro.get_node("Card/Lines/Title")
	var subtitle: Label = intro.get_node("Card/Lines/Theme")
	check(intro.visible and heading.text == "第 %d 关 · %s" % [number, title] and subtitle.text == theme, "incorrect level introduction")
	var font := heading.get_theme_font("font")
	for character in heading.text + subtitle.text:
		check(font.has_char(character.unicode_at(0)), "missing intro glyph: %s" % character)

func check_hint_glyphs() -> void:
	var label: Label = current_scene.get_node("%Label")
	for character in label.text:
		check(label.get_theme_font("font").has_char(character.unicode_at(0)), "missing hint glyph: %s" % character)

func ground_points() -> PackedVector2Array:
	var ground: Polygon2D = current_scene.get_node("Courtyard/Ground")
	return ground.polygon

func choose_test_spawn() -> void:
	var key: Area2D = current_scene.get_node("Courtyard/Key")
	var spots: PackedVector2Array = key.get("spawn_positions")
	check(spots.size() == 3 and spots.has(key.position), "only a defined hiding spot can be selected")
	print(current_scene.name, " selected: ", key.position)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--spawn="):
			var index := arg.trim_prefix("--spawn=").to_int()
			if index >= 0 and index < spots.size():
				key.position = spots[index]

func _run() -> void:
	check(change_scene_to_file("res://scenes/main.tscn") == OK, "main could not open")
	await scene_changed
	await run_frames(5)
	var p: CharacterBody2D = current_scene.get_node("Player")
	var msg: Control = current_scene.get_node("%Message")
	check(p.position == Vector2(0,190), "stage 1 spawn changed")
	check_intro(1, "庭院", "提灯初行，寻找钥匙")
	check(current_scene.get_node("Courtyard/Key").position == Vector2(-70, 110), "tutorial key stays fixed")
	check(ground_points().size() > 4, "stage 1 courtyard should include the west alcove outline")
	check(current_scene.get_node("Courtyard/Door").position == Vector2(0, -416), "stage 1 exit stays on the north wall")
	check(str(current_scene.get_node("Courtyard/Door/Visual").texture.resource_path).ends_with("moon_gate.png"), "stage 1 exit should be a moon gate")
	check(current_scene.has_node("Courtyard/Obstacles/AlcoveBamboo"), "stage 1 west alcove should have bamboo")
	check(current_scene.has_node("Courtyard/Obstacles/AlcoveBambooOccluder"), "bamboo should cast a lantern shadow")
	await place(p, Vector2(-430, 70))
	check(p.position.distance_to(Vector2(-430, 70)) < 8, "stage 1 west alcove should be reachable")
	var alcove_leaf := current_scene.get_node("Courtyard/AlcoveClues/AlcoveLeaf") as Sprite2D
	var door_leaf := current_scene.get_node("Courtyard/AlcoveClues/DoorLeaf") as Sprite2D
	check(alcove_leaf.texture != null and alcove_leaf.texture == door_leaf.texture, "stage 1 alcove leaf must match the door clue")
	await place(p, Vector2(0,-388))
	check(msg.visible and not p.get("has_key"), "stage 1 unkeyed door should show hint")
	check(current_scene.get_node("%Label").text == "还要先找到钥匙。", "unkeyed door hint text changed")
	check_hint_glyphs()
	await place(p, Vector2(0,190))
	check(not msg.visible, "stage 1 hint should clear on exit")
	await place(p, Vector2(-70,110))
	check(p.get("has_key") and not is_instance_valid(current_scene.get_node_or_null("Courtyard/Key")), "stage 1 pickup did not register")
	var notice: PanelContainer = current_scene.get_node("UI/KeyPickupNotice")
	var caption: Label = notice.get_node("Label")
	check(notice.visible and caption.text == "已拾取钥匙", "key pickup must show the notice")
	for character in caption.text:
		check(caption.get_theme_font("font").has_char(character.unicode_at(0)), "missing notice glyph")
	await run_frames(130)
	check(not notice.visible, "key pickup notice must fade")
	p.pick_up_key()
	await run_frames(2)
	check(not notice.visible, "duplicate pickup must not show a second notice")
	p.position = Vector2(0,-388)
	await run_frames(12)
	check(current_scene.scene_file_path == "res://scenes/corridor.tscn", "stage 1 keyed door did not advance")
	if failures:
		quit(1)
		return
	p = current_scene.get_node("Player")
	msg = current_scene.get_node("%Message")
	check(p.position == Vector2(0,233) and not p.get("has_key"), "stage 2 must initialize a fresh player")
	check(not msg.visible and current_scene.has_node("Courtyard/Key"), "stage 2 inherited stale UI or missing key")
	check_intro(2, "回廊", "读懂沿途的痕迹")
	check(not current_scene.get_node("UI/KeyPickupNotice").visible, "new level must not inherit the pickup notice")
	check(ground_points().size() > 4, "stage 2 corridor should use a non-rectangular outline")
	var stage2_door: Node2D = current_scene.get_node("Courtyard/Door")
	check(stage2_door.position.x > 600 and absf(stage2_door.position.y + 404) < 2, "stage 2 exit must sit on the east wall")
	check(current_scene.has_node("Courtyard/CoveredRoof"), "stage 2 should show a covered corridor")
	check(current_scene.has_node("Courtyard/Obstacles/GroveBamboo"), "stage 2 key alcove should sit by bamboo")
	choose_test_spawn()
	if "--side-yard" in OS.get_cmdline_user_args():
		var clue := current_scene.get_node("Courtyard/SideYardClues/FallenSign/Leaf") as Sprite2D
		var marker := current_scene.get_node("Courtyard/SideYardClues/WestMarker/Leaf") as Sprite2D
		check(clue.texture != null and clue.texture == marker.texture, "side-yard clue must match the west marker")
		await walk("move_right", 72)
		await walk("move_up", 42)
		check(p.position.distance_to(clue.global_position) < 60 and not p.get("has_key"), "south entrance should reach the optional clue")
		await walk("move_up", 52)
		await walk("move_left", 72)
		check(absf(p.position.x) < 13 and p.position.y < -50, "north opening must rejoin the main route")
		var crossing := current_scene.get_node("Courtyard/SideYardClues/CrossingMarker/Leaf") as Sprite2D
		check(crossing.texture == clue.texture, "crossing must repeat the optional leaf clue")
		check(p.global_position.distance_to(crossing.global_position) < 110, "crossing clue should be inside lantern range when rejoining the route")
		check(crossing.light_mask == clue.light_mask and not p.get("has_key"), "clue is a lit visual, not an automatic pickup")
		await walk("move_up", 61)
	else:
		await walk("move_up", 154)
	await walk("move_up",36)
	check(p.position.y > -330 and p.position.y < -310, "center divider must block movement")
	# Walk via the east opening into the north hall, then continue east to the side door.
	await walk("move_right",75)
	await walk("move_up",36)
	check(p.position.y < -360, "east opening should allow passage into the north hall")
	await walk("move_right", 150)
	check(msg.visible and not p.get("has_key"), "stage 2 door must require its own key")
	check(current_scene.get_node("%Label").text == "还要先找到钥匙。", "stage 2 unkeyed door hint text changed")
	await walk("move_left", 290)
	await walk("move_down", 78)
	check(p.position.x < -240 and p.position.y > -220, "west alcove path should be reachable from the north hall")
	var stage2_key := current_scene.get_node_or_null("Courtyard/Key") as Area2D
	if stage2_key:
		await place(p, stage2_key.position)
	check(p.get("has_key"), "stage 2 west alcove should be accessible")
	check(current_scene.get_node("UI/KeyPickupNotice").visible, "stage 2 must show pickup notice")
	await place(p, Vector2(248, -404))
	var bend := current_scene.get_node("Courtyard/SideYardClues/BendMarker/Leaf") as Sprite2D
	check(bend.texture != null and p.global_position.distance_to(bend.global_position) < 40, "north hall bend should show the eastbound leaf clue")
	await place(p, Vector2(692, -404))
	await run_frames(12)
	check(current_scene.scene_file_path == "res://scenes/shadow_lane.tscn", "stage 2 keyed door must advance to shadow lane")
	if failures:
		quit(1)
		return
	p = current_scene.get_node("Player")
	msg = current_scene.get_node("%Message")
	check(not p.get("has_key"), "stage 3 must require its own key")
	check_intro(3, "影巷", "留意光与影的线索")
	check(ground_points().size() > 4, "stage 3 shadow lane should use connected yards")
	var stage3_door: Node2D = current_scene.get_node("Courtyard/Door")
	check(stage3_door.position.x < -500 and absf(stage3_door.position.y - 100) < 2, "stage 3 exit must sit on the west wall")
	check(current_scene.has_node("Courtyard/ZigzagBridge"), "stage 3 west yard should have a zigzag bridge")
	check(current_scene.has_node("Courtyard/Obstacles/YardBamboo"), "stage 3 west yard should have bamboo")
	choose_test_spawn()
	await walk("move_up", 70)
	check(p.position.y > -12 and p.position.y < 4, "the center screen must block a straight path north")
	var wall := current_scene.get_node("Courtyard/Obstacles/Stub") as CollisionShape2D
	var post := current_scene.get_node("Courtyard/Obstacles/ShadowPost") as CollisionShape2D
	var lamp := current_scene.get_node("Courtyard/FixedLamp") as PointLight2D
	var gap_crossing: Variant = Geometry2D.line_intersects_line(lamp.global_position, (post.global_position - lamp.global_position).normalized(), Vector2(0, wall.position.y), Vector2.RIGHT)
	check(gap_crossing is Vector2 and gap_crossing.x > 150 and gap_crossing.x < 300, "the post shadow should point into the eastern gap")
	check(lamp.shadow_enabled and current_scene.has_node("Courtyard/Obstacles/ShadowPostOccluder"), "the cue must cast a real shadow")
	await place(p, Vector2(0, 190))
	await walk("move_left", 120)
	check(p.position.x < -360 and not p.get("has_key"), "west yard should be an optional side path")
	await place(p, Vector2(-592, 100))
	check(msg.visible and not p.get("has_key"), "stage 3 door must require its own key")
	check(current_scene.get_node("%Label").text == "还要先找到钥匙。", "stage 3 unkeyed door hint text changed")
	await place(p, Vector2(0, 190))
	await walk("move_up", 70)
	await walk("move_right", 57)
	await walk("move_up", 45)
	check(not p.get("has_key") and p.position.y < -145, "finding the branch must not collect the hidden key")
	await walk("move_right", 22)
	check(p.position.x < 211 and not p.get("has_key"), "the nook screen must block a shortcut through the wall")
	await walk("move_up", 40)
	await walk("move_right", 22)
	await walk("move_down", 39)
	check(p.get("has_key"), "the north opening must lead into the key nook")
	check(current_scene.get_node("UI/KeyPickupNotice").visible, "stage 3 must show pickup notice")
	check(not current_scene.get_node("UI/LevelIntro").visible, "intro should fade without blocking exploration")
	await place(p, Vector2(-592, 100))
	await run_frames(12)
	check(current_scene.scene_file_path == "res://scenes/bamboo_grove.tscn", "stage 3 keyed door must advance to bamboo grove")
	if failures:
		quit(1)
		return
	p = current_scene.get_node("Player")
	msg = current_scene.get_node("%Message")
	check(p.position == Vector2(470, -60) and not p.get("has_key"), "stage 4 must start at the east entrance without a key")
	check_intro(4, "竹林", "穿过竹影，寻找钥匙")
	check(ground_points().size() > 4, "stage 4 bamboo grove should use an irregular outline")
	var stage4_door: Node2D = current_scene.get_node("Courtyard/Door")
	check(stage4_door.position.y > 300 and absf(stage4_door.position.x + 180) < 2, "stage 4 exit must sit at the southwest moon gate")
	check(stage4_door.position.y > 0, "stage 4 exit must not sit on the north wall")
	check(str(current_scene.get_node("Courtyard/Door/Visual").texture.resource_path).ends_with("moon_gate.png"), "stage 4 exit should be a moon gate")
	check(current_scene.has_node("Courtyard/YueyangTowerVisual"), "stage 4 should show Yueyang Tower")
	check(current_scene.has_node("Courtyard/PondVisual"), "stage 4 should have a pond")
	check(current_scene.has_node("Courtyard/StreamVisual"), "stage 4 should have a stream")
	check(current_scene.has_node("Courtyard/StepStone0"), "stage 4 stream should have stepping stones")
	check(current_scene.has_node("Courtyard/Obstacles/PocketBambooA"), "stage 4 key pocket should sit by bamboo")
	check(current_scene.has_node("Courtyard/Obstacles/PocketBambooAOccluder"), "bamboo should cast a lantern shadow")
	check(current_scene.has_node("Courtyard/TowerPath") and current_scene.has_node("Courtyard/EastEntryPath") and current_scene.has_node("Courtyard/ExitPath"), "stage 4 should keep short disconnected paths")
	choose_test_spawn()
	var stage4_key := current_scene.get_node_or_null("Courtyard/Key") as Area2D
	check(stage4_key != null and stage4_key.position.x < -480, "stage 4 key should hide in the west bamboo pocket")
	await place(p, Vector2(-180, 348))
	check(msg.visible and not p.get("has_key"), "stage 4 door must require its own key")
	check(current_scene.get_node("%Label").text == "还要先找到钥匙。", "stage 4 unkeyed door hint text changed")
	await place(p, Vector2(470, -60))
	await walk("move_left", 40)
	check(p.position.x < 430 and not p.get("has_key"), "east entrance should open into the grove")
	await place(p, Vector2(-200, -20))
	await walk("move_down", 20)
	check(p.position.y < 20, "the stream must block a crossing away from the stepping stones")
	await place(p, Vector2(40, 48))
	await walk("move_down", 36)
	check(p.position.y > 90, "stepping stones should cross the stream")
	if stage4_key:
		await place(p, stage4_key.position)
	check(p.get("has_key"), "stage 4 west bamboo pocket should be accessible")
	check(current_scene.get_node("UI/KeyPickupNotice").visible, "stage 4 must show pickup notice")
	await place(p, Vector2(-500, -280))
	check(p.position.distance_to(Vector2(-500, -280)) < 12, "the Yueyang Tower path should be reachable")
	await place(p, Vector2(-180, 348))
	await run_frames(12)
	check(msg.visible and msg.get_node("Card/Label").text.begins_with("四个庭院都走完了"), "stage 4 keyed door must show the ending")
	check_hint_glyphs()
	var end_position := p.position
	await walk("move_right", 25)
	check(p.position == end_position, "ending should lock player movement")
	print("Four-courtyard regression: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
