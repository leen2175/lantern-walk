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
	await place(p, Vector2(0,-388))
	check(msg.visible and not p.get("has_key"), "stage 1 unkeyed door should show hint")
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
	# Walk via the east opening to the north door, then the west path to the key.
	await walk("move_right",75)
	await walk("move_up",36)
	check(p.position.y < -410, "east opening should allow passage")
	await walk("move_left",75)
	check(msg.visible and not p.get("has_key"), "stage 2 door must require its own key")
	await walk("move_down",11)
	await walk("move_left",90)
	await walk("move_down",69)
	check(p.get("has_key"), "stage 2 west alcove should be accessible")
	check(current_scene.get_node("UI/KeyPickupNotice").visible, "stage 2 must show pickup notice")
	await walk("move_up",69)
	await walk("move_right",90)
	await walk("move_up", 16)
	check(current_scene.scene_file_path == "res://scenes/shadow_lane.tscn", "stage 2 keyed door must advance to shadow lane")
	if failures:
		quit(1)
		return
	p = current_scene.get_node("Player")
	msg = current_scene.get_node("%Message")
	check(not p.get("has_key"), "stage 3 must require its own key")
	check_intro(3, "影巷", "留意光与影的线索")
	choose_test_spawn()
	await walk("move_up", 70)
	check(p.position.y > -12 and p.position.y < 4, "the center screen must block a straight path north")
	var wall := current_scene.get_node("Courtyard/Obstacles/Stub") as CollisionShape2D
	var post := current_scene.get_node("Courtyard/Obstacles/ShadowPost") as CollisionShape2D
	var lamp := current_scene.get_node("Courtyard/FixedLamp") as PointLight2D
	var gap_crossing: Variant = Geometry2D.line_intersects_line(lamp.global_position, (post.global_position - lamp.global_position).normalized(), Vector2(0, wall.position.y), Vector2.RIGHT)
	check(gap_crossing is Vector2 and gap_crossing.x > 150 and gap_crossing.x < 300, "the post shadow should point into the eastern gap")
	check(lamp.shadow_enabled and current_scene.has_node("Courtyard/Obstacles/ShadowPostOccluder"), "the cue must cast a real shadow")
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
	await walk("move_up", 45)
	await walk("move_left", 84)
	await walk("move_up", 25)
	check(msg.visible and msg.get_node("Card/Label").text.begins_with("走到了门口"), "stage 3 keyed door must show the ending")
	var end_position := p.position
	await walk("move_right", 25)
	check(p.position == end_position, "ending should lock player movement")
	print("Three-courtyard regression: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
