extends SceneTree
## Run: godot --headless --path . --script res://tests/examine.gd

var failures := 0

const PROMPT_TEXT := "按 E 或点击查看"
const CLOSE_HINT := "按 E 或点击收起"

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
	await run_frames(8)
	return current_scene.get_node("Player")

func place(p: CharacterBody2D, pos: Vector2) -> void:
	p.position = pos
	await run_frames(6)

func press_examine() -> void:
	var event := InputEventAction.new()
	event.action = "examine"
	event.pressed = true
	root.push_input(event, true)
	await run_frames(2)

func click_world(world: Vector2) -> void:
	var screen: Vector2 = current_scene.get_viewport().get_canvas_transform() * world
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = screen
	press.global_position = screen
	root.push_input(press, true)
	await run_frames(2)

func examine_ui() -> Node:
	return current_scene.get_node("UI/Examine")

func spots() -> Array:
	var result: Array = []
	for node in get_nodes_in_group("examine_spots"):
		if current_scene.is_ancestor_of(node):
			result.append(node)
	return result

func check_scene_spots(expected: int) -> void:
	var found := spots()
	check(found.size() == expected, "expected %d examine spots, found %d" % [expected, found.size()])
	var font: Font = examine_ui().get_node("CardBox/Card/Lines/Title").get_theme_font("font")
	for spot in found:
		for character in spot.spot_title + spot.spot_text:
			check(font.has_char(character.unicode_at(0)), "missing examine glyph: %s" % character)

func open_card(p: CharacterBody2D, stand: Vector2, expected_title: String, label: String) -> void:
	await place(p, stand)
	check(p.position.distance_to(stand) < 12.0, "%s stand should be reachable" % label)
	var prompt: Control = examine_ui().get_node("Prompt")
	check(prompt.is_visible_in_tree(), "%s should show the prompt" % label)
	await press_examine()
	var card: Control = examine_ui().get_node("CardBox")
	var title: Label = examine_ui().get_node("CardBox/Card/Lines/Title")
	check(card.is_visible_in_tree() and title.text == expected_title, "%s card should open with its title" % label)

func _run() -> void:
	check(InputMap.has_action("examine"), "examine action missing from the input map")
	var key_events := InputMap.action_get_events("examine").filter(func(e): return e is InputEventKey)
	check(key_events.size() >= 1, "examine needs a key binding")
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		check(InputMap.has_action(action), "%s must stay in the input map" % action)

	var p := await load_level("res://scenes/main.tscn")
	check_scene_spots(2)
	var prompt: Control = examine_ui().get_node("Prompt")
	var card: Control = examine_ui().get_node("CardBox")
	var title: Label = examine_ui().get_node("CardBox/Card/Lines/Title")
	var close_hint: Label = examine_ui().get_node("CardBox/Card/Lines/Close")
	for character in PROMPT_TEXT + CLOSE_HINT:
		check(title.get_theme_font("font").has_char(character.unicode_at(0)), "missing prompt glyph: %s" % character)
	check(not prompt.is_visible_in_tree(), "prompt must stay hidden away from the hall")

	await place(p, Vector2(0, 60))
	check(prompt.is_visible_in_tree() and prompt.get_node("Label").text == PROMPT_TEXT, "standing at the hall should show the prompt")
	await press_examine()
	check(card.is_visible_in_tree() and title.text == "祈年殿", "examine key should open the hall card")
	check(not prompt.is_visible_in_tree(), "prompt should hide while the card is open")
	check(close_hint.text == CLOSE_HINT, "card should show the close hint")
	await press_examine()
	check(not card.is_visible_in_tree(), "examine key should close the card")
	check(prompt.is_visible_in_tree(), "prompt should return after closing")

	var before_click := p.position
	await click_world(Vector2(0, -30))
	check(card.is_visible_in_tree(), "clicking the hall should open the card")
	await run_frames(20)
	check(p.position.distance_to(before_click) < 2.0, "opening the card must not start a walk")
	var before_close := p.position
	await click_world(Vector2(140, 60))
	check(not card.is_visible_in_tree(), "clicking away should close the card")
	await run_frames(20)
	check(p.position.distance_to(before_close) < 2.0, "closing the card must not start a walk")

	await press_examine()
	check(card.is_visible_in_tree(), "card should reopen")
	await place(p, Vector2(0, 190))
	check(not card.is_visible_in_tree(), "walking away should close the card")
	check(not prompt.is_visible_in_tree(), "prompt should hide away from the hall")

	await click_world(Vector2(0, -30))
	await run_frames(30)
	check(not card.is_visible_in_tree(), "clicking the hall from afar must not open the card")
	check(p.position.distance_to(Vector2(0, 190)) > 20.0, "clicking the hall from afar should still walk")

	await place(p, Vector2(0, 60))
	Input.action_press("move_left")
	await run_frames(15)
	Input.action_release("move_left")
	check(p.position.x < -20.0, "keyboard movement must keep working near a spot")
	check(not card.is_visible_in_tree(), "moving should not open the card")

	await open_card(p, Vector2(-430, 90), "醉翁亭", "the alcove pavilion")

	p = await load_level("res://scenes/corridor.tscn")
	check_scene_spots(1)
	await open_card(p, Vector2(40, 100), "牌坊", "the corridor memorial arch")

	p = await load_level("res://scenes/shadow_lane.tscn")
	check_scene_spots(1)
	await open_card(p, Vector2(-520, 100), "湖心亭", "the lake pavilion")

	p = await load_level("res://scenes/bamboo_grove.tscn")
	check_scene_spots(1)
	await open_card(p, Vector2(-560, -269), "岳阳楼", "Yueyang Tower")

	p = await load_level("res://scenes/rockery.tscn")
	check_scene_spots(1)
	await open_card(p, Vector2(0, 362), "见山楼", "Jianshan Tower")

	p = await load_level("res://scenes/lotus_pond.tscn")
	check_scene_spots(1)
	await open_card(p, Vector2(100, 342), "远香堂", "Yuanxiang Hall")

	print("Examine test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
