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

func body_blocked(p: CharacterBody2D, pos: Vector2) -> bool:
	var space := p.get_world_2d().direct_space_state
	var params := PhysicsShapeQueryParameters2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 28)
	params.shape = rect
	params.transform = Transform2D(0.0, pos)
	params.exclude = [p.get_rid()]
	return not space.intersect_shape(params, 1).is_empty()

func release_moves() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)

func walk_to(p: CharacterBody2D, goal: Vector2) -> bool:
	var step := 4.0
	var start := p.position
	var parents := {start: start}
	var queue: Array[Vector2] = [start]
	var dirs := [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]
	var found := start
	var reached := start.distance_to(goal) <= 12.0
	while not queue.is_empty() and not reached:
		var cur: Vector2 = queue.pop_front()
		for d in dirs:
			var nxt: Vector2 = cur + d
			if parents.has(nxt):
				continue
			if nxt.x < -760 or nxt.x > 620 or nxt.y < -540 or nxt.y > 460:
				continue
			if body_blocked(p, nxt):
				continue
			parents[nxt] = cur
			queue.append(nxt)
			if nxt.distance_to(goal) <= 12.0:
				found = nxt
				reached = true
				break
	if not reached:
		return false
	var path: Array[Vector2] = [goal]
	var walk := found
	while walk != start:
		path.push_front(walk)
		walk = parents[walk]
	for point in path:
		var frames := 0
		while p.position.distance_to(point) > 6.0 and frames < 80:
			release_moves()
			var delta := point - p.position
			if absf(delta.x) > 1.5:
				Input.action_press("move_right" if delta.x > 0.0 else "move_left")
			if absf(delta.y) > 1.5:
				Input.action_press("move_down" if delta.y > 0.0 else "move_up")
			await physics_frame
			frames += 1
		release_moves()
		await run_frames(1)
	return p.position.distance_to(goal) <= 16.0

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
	var taihu := current_scene.get_node_or_null("Courtyard/Obstacles/TaihuSouthEastOccluder") as LightOccluder2D
	check(taihu != null and taihu.occluder != null and taihu.occluder.polygon.size() > 4, "Taihu stones should cast a rounded lantern shadow")
	var body: Sprite2D = p.get_node("Body")
	await walk("move_right", 20)
	check(not body.flip_h, "walking right should face right")
	await walk("move_left", 40)
	check(body.flip_h, "walking left should face left")
	await walk("move_up", 12)
	check(body.flip_h, "vertical movement should keep the last facing")
	check(p.get_node("Lantern").position.x < 0.0, "a flipped player should carry the lantern in the mirrored hand")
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
	var hud: Control = current_scene.get_node("UI/KeyHud")
	check(hud.visible, "key pickup must show the persistent hud icon")
	var stick: Node2D = current_scene.get_node("UI/TouchMove")
	stick.show()
	var intro_card: Control = current_scene.get_node("UI/LevelIntro/Card")
	check(not hud.get_global_rect().intersects(Rect2(stick.position - Vector2(86, 86), Vector2(172, 172))), "key hud must not cover the touch stick")
	check(not hud.get_global_rect().intersects(intro_card.get_global_rect()), "key hud must not cover the intro card")
	check(not hud.get_global_rect().intersects(notice.get_global_rect()), "key hud must not cover the pickup notice")
	stick.hide()
	for character in caption.text:
		check(caption.get_theme_font("font").has_char(character.unicode_at(0)), "missing notice glyph")
	await run_frames(130)
	check(not notice.visible, "key pickup notice must fade")
	check(hud.visible, "key hud must stay after the notice fades")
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
	check(not current_scene.get_node("UI/KeyHud").visible, "new level must not inherit the key hud")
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
	check(current_scene.get_node("UI/KeyHud").visible, "stage 2 must show the key hud after its own pickup")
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
	check(current_scene.has_node("Courtyard/PondBody/PondOccluder"), "the bamboo pond should cast a lantern shadow")
	check(current_scene.has_node("Courtyard/StreamBody/StreamWestOccluder") and current_scene.has_node("Courtyard/StreamBody/StreamEastOccluder"), "the bamboo stream should cast a lantern shadow")
	check(current_scene.has_node("Courtyard/TowerPath") and current_scene.has_node("Courtyard/EastEntryPath") and current_scene.has_node("Courtyard/ExitPath"), "stage 4 should keep short disconnected paths")
	var grove_entry := current_scene.get_node("Courtyard/PathClues/EntryLeaf") as Sprite2D
	var grove_pocket := current_scene.get_node("Courtyard/PathClues/PocketLeaf") as Sprite2D
	check(grove_entry.texture != null and grove_entry.texture == grove_pocket.texture, "stage 4 path leaves must match")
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
	var stage4_spots: Array[Vector2] = [Vector2(-520, 180), Vector2(-536, 158), Vector2(-504, 202)]
	for i in stage4_spots.size():
		if i > 0:
			check(change_scene_to_file("res://scenes/bamboo_grove.tscn") == OK, "stage 4 could not reopen for key spawn")
			await scene_changed
			await run_frames(5)
			p = current_scene.get_node("Player")
			msg = current_scene.get_node("%Message")
		stage4_key = current_scene.get_node_or_null("Courtyard/Key") as Area2D
		check(stage4_key != null, "stage 4 key should still be hidden before the walk")
		if stage4_key:
			stage4_key.position = stage4_spots[i]
		await place(p, Vector2(-400, 180))
		check(p.position.distance_to(Vector2(-400, 180)) < 12.0, "stage 4 player should stand outside the west bamboo pocket")
		check(p.position.distance_to(stage4_spots[i]) > 40.0, "stage 4 walk must start outside the key pocket")
		var walked := await walk_to(p, stage4_spots[i])
		check(walked and p.get("has_key"), "stage 4 should walk to key spawn %d from outside the pocket" % i)
		check(current_scene.get_node("UI/KeyPickupNotice").visible, "stage 4 must show pickup notice")
	await place(p, Vector2(-500, -280))
	check(p.position.distance_to(Vector2(-500, -280)) < 12, "the Yueyang Tower path should be reachable")
	await place(p, Vector2(-180, 348))
	await run_frames(12)
	check(current_scene.scene_file_path == "res://scenes/rockery.tscn", "stage 4 keyed door must advance to rockery")
	if failures:
		quit(1)
		return
	p = current_scene.get_node("Player")
	msg = current_scene.get_node("%Message")
	check(p.position == Vector2(500, -36) and not p.get("has_key"), "stage 5 must start at the northeast entrance without a key")
	check_intro(5, "假山", "绕过假山，寻找钥匙")
	check(ground_points().size() > 4, "stage 5 rockery should use an irregular outline")
	var stage5_door: Node2D = current_scene.get_node("Courtyard/Door")
	check(stage5_door.position.x < -700 and absf(stage5_door.position.y - 248) < 2, "stage 5 exit must sit on the lower west moon gate")
	check(stage5_door.position.x < 0 and stage5_door.position.y > 0, "stage 5 exit must not sit opposite the northeast entrance")
	check(str(current_scene.get_node("Courtyard/Door/Visual").texture.resource_path).ends_with("moon_gate.png"), "stage 5 exit should be a moon gate")
	check(current_scene.has_node("Courtyard/JianshanTowerVisual"), "stage 5 should show 见山楼")
	check(current_scene.has_node("Courtyard/Obstacles/RockeryA"), "stage 5 should have rockery clusters")
	check(current_scene.has_node("Courtyard/Obstacles/RockeryAOccluder"), "rockery should cast a lantern shadow")
	check(current_scene.has_node("Courtyard/Obstacles/RockeryPocketN1"), "stage 5 key pocket should sit by rockery stones")
	check(current_scene.has_node("Courtyard/EastEntryPath") and current_scene.has_node("Courtyard/TowerPath") and current_scene.has_node("Courtyard/ExitPath"), "stage 5 should keep short disconnected paths")
	var rock_entry := current_scene.get_node("Courtyard/PathClues/EntryLeaf") as Sprite2D
	var rock_pocket := current_scene.get_node("Courtyard/PathClues/PocketLeaf") as Sprite2D
	check(rock_entry.texture != null and rock_entry.texture == rock_pocket.texture, "stage 5 path leaves must match")
	choose_test_spawn()
	var stage5_key := current_scene.get_node_or_null("Courtyard/Key") as Area2D
	check(stage5_key != null and stage5_key.position.x > 400 and stage5_key.position.y > 200, "stage 5 key should hide in the southeast rockery pocket")
	await place(p, Vector2(-700, 248))
	check(msg.visible and not p.get("has_key"), "stage 5 door must require its own key")
	check(current_scene.get_node("%Label").text == "还要先找到钥匙。", "stage 5 unkeyed door hint text changed")
	await place(p, Vector2(500, -36))
	await walk("move_left", 40)
	check(p.position.x < 470 and not p.get("has_key"), "northeast entrance should open into the rockery")
	var stage5_spots: Array[Vector2] = [Vector2(448, 248), Vector2(432, 232), Vector2(440, 264)]
	for i in stage5_spots.size():
		if i > 0:
			check(change_scene_to_file("res://scenes/rockery.tscn") == OK, "stage 5 could not reopen for key spawn")
			await scene_changed
			await run_frames(5)
			p = current_scene.get_node("Player")
			msg = current_scene.get_node("%Message")
		stage5_key = current_scene.get_node_or_null("Courtyard/Key") as Area2D
		check(stage5_key != null, "stage 5 key should still be hidden before the walk")
		if stage5_key:
			stage5_key.position = stage5_spots[i]
		await place(p, Vector2(300, 248))
		check(p.position.distance_to(Vector2(300, 248)) < 12.0, "stage 5 player should stand outside the southeast rockery pocket")
		check(p.position.distance_to(stage5_spots[i]) > 40.0, "stage 5 walk must start outside the key pocket")
		var walked := await walk_to(p, stage5_spots[i])
		check(walked and p.get("has_key"), "stage 5 should walk to key spawn %d from outside the pocket" % i)
		check(current_scene.get_node("UI/KeyPickupNotice").visible, "stage 5 must show pickup notice")
	await place(p, Vector2(0, 250))
	check(p.position.distance_to(Vector2(0, 250)) < 12, "the 见山楼 path should be reachable")
	var reached_gate := await walk_to(p, Vector2(-660, 248))
	check(reached_gate, "stage 5 should walk from the key pocket side to the lower west moon gate")
	await walk("move_left", 24)
	await run_frames(12)
	check(current_scene.scene_file_path == "res://scenes/lotus_pond.tscn", "stage 5 keyed door must advance to lotus pond")
	if failures:
		quit(1)
		return
	p = current_scene.get_node("Player")
	msg = current_scene.get_node("%Message")
	release_moves()
	await run_frames(3)
	check(not p.get("has_key"), "stage 6 must initialize without a key")
	check(p.position.x > 400 and absf(p.position.y - 20) < 40, "stage 6 must start near the east entrance")
	await place(p, Vector2(500, 20))
	check_intro(6, "荷塘", "绕过荷塘，寻找钥匙")
	check(ground_points().size() > 4, "stage 6 lotus pond should use an irregular outline")
	var stage6_door: Node2D = current_scene.get_node("Courtyard/Door")
	check(stage6_door.position.y > 300 and absf(stage6_door.position.x + 160) < 2, "stage 6 exit must sit at the south moon gate left of center")
	check(stage6_door.position.y > 0 and stage6_door.position.x < 0, "stage 6 exit must not sit opposite the east entrance")
	check(str(current_scene.get_node("Courtyard/Door/Visual").texture.resource_path).ends_with("moon_gate.png"), "stage 6 exit should be a moon gate")
	check(current_scene.has_node("Courtyard/YuanxiangHallVisual"), "stage 6 should show 远香堂")
	check(current_scene.has_node("Courtyard/PondVisual"), "stage 6 should have a lotus pond")
	check(current_scene.has_node("Courtyard/LeafA"), "stage 6 pond should show lotus leaves")
	check(current_scene.has_node("Courtyard/BloomA"), "stage 6 pond should show lotus blooms")
	check(current_scene.has_node("Courtyard/Obstacles/WillowA"), "stage 6 should have willows")
	check(current_scene.has_node("Courtyard/Obstacles/WillowAOccluder"), "willows should cast a lantern shadow")
	var lotus := current_scene.get_node_or_null("Courtyard/PondBody/PondPolyOccluder") as LightOccluder2D
	check(lotus != null and lotus.occluder != null and lotus.occluder.polygon.size() >= 8, "the lotus pond polygon should cast a lantern shadow")
	check(current_scene.has_node("Courtyard/Obstacles/PocketWillowN"), "stage 6 key pocket should sit by garden planting")
	check(current_scene.has_node("Courtyard/EastEntryPath") and current_scene.has_node("Courtyard/HallPath") and current_scene.has_node("Courtyard/ExitPath"), "stage 6 should keep short disconnected paths")
	var lotus_entry := current_scene.get_node("Courtyard/PathClues/EntryLeaf") as Sprite2D
	var lotus_pocket := current_scene.get_node("Courtyard/PathClues/PocketLeaf") as Sprite2D
	check(lotus_entry.texture != null and lotus_entry.texture == lotus_pocket.texture, "stage 6 path leaves must match")
	choose_test_spawn()
	var stage6_key := current_scene.get_node_or_null("Courtyard/Key") as Area2D
	check(stage6_key != null and stage6_key.position.x < -480 and stage6_key.position.y < -280, "stage 6 key should hide in the northwest pocket")
	check(stage6_key.position.x > -560, "stage 6 key pocket must stay open toward the east")
	await place(p, Vector2(-160, 388))
	check(msg.visible and not p.get("has_key"), "stage 6 door must require its own key")
	check(current_scene.get_node("%Label").text == "还要先找到钥匙。", "stage 6 unkeyed door hint text changed")
	await place(p, Vector2(500, 20))
	await walk("move_left", 40)
	check(p.position.x < 470 and not p.get("has_key"), "east entrance should open into the lotus garden")
	await place(p, Vector2(0, -220))
	await walk("move_down", 50)
	check(p.position.y < -140, "the lotus pond must block walking across the water")
	await place(p, Vector2(100, 220))
	check(p.position.distance_to(Vector2(100, 220)) < 12, "the 远香堂 path should be reachable")
	var stage6_spots: Array[Vector2] = [Vector2(-520, -336), Vector2(-520, -352), Vector2(-512, -320)]
	for i in stage6_spots.size():
		if i > 0:
			check(change_scene_to_file("res://scenes/lotus_pond.tscn") == OK, "stage 6 could not reopen for key spawn")
			await scene_changed
			await run_frames(5)
			p = current_scene.get_node("Player")
			msg = current_scene.get_node("%Message")
		stage6_key = current_scene.get_node_or_null("Courtyard/Key") as Area2D
		check(stage6_key != null, "stage 6 key should still be hidden before the walk")
		if stage6_key:
			stage6_key.position = stage6_spots[i]
		await place(p, Vector2(-400, -340))
		check(p.position.distance_to(Vector2(-400, -340)) < 12.0, "stage 6 player should stand outside the northwest key pocket")
		check(p.position.distance_to(stage6_spots[i]) > 40.0, "stage 6 walk must start outside the key pocket")
		var walked := await walk_to(p, stage6_spots[i])
		check(walked and p.get("has_key"), "stage 6 should walk to key spawn %d from outside the pocket" % i)
		check(current_scene.get_node("UI/KeyPickupNotice").visible, "stage 6 must show pickup notice")
	var reached_south := await walk_to(p, Vector2(-160, 360))
	check(reached_south, "stage 6 should walk from the key pocket side to the south moon gate")
	await walk("move_down", 24)
	await run_frames(12)
	check(msg.visible and msg.get_node("Card/Lines/Label").text.begins_with("六个庭院都走完了"), "stage 6 keyed door must show the ending")
	check_hint_glyphs()
	var restart: Label = current_scene.get_node("%Restart")
	check(restart.visible and restart.text == "重新开始", "ending should offer a restart")
	for character in restart.text:
		check(restart.get_theme_font("font").has_char(character.unicode_at(0)), "missing restart glyph: %s" % character)
	var end_position := p.position
	await walk("move_up", 25)
	check(p.position == end_position, "ending should lock player movement")
	print("Six-courtyard regression: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
