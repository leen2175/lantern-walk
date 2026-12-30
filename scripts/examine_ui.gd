extends Control

## Prompt and card for the examine action. One instance lives in the UI of every
## courtyard; examine spots register themselves through the "examine_spots" group.
## Taps arrive as emulated mouse clicks, so only mouse buttons are handled here.

const PROMPT_TEXT := "按 E 或点击查看"
const CLOSE_HINT := "按 E 或点击收起"

@onready var prompt: Control = $Prompt
@onready var prompt_label: Label = $Prompt/Label
@onready var card: Control = $CardBox
@onready var title_label: Label = $CardBox/Card/Lines/Title
@onready var text_label: Label = $CardBox/Card/Lines/Text
@onready var close_label: Label = $CardBox/Card/Lines/Close
@onready var _touch_move := get_node_or_null("../TouchMove")

var _spots: Array[Area2D] = []
var _open_spot: Area2D = null


func _ready() -> void:
	prompt_label.text = PROMPT_TEXT
	close_label.text = CLOSE_HINT
	call_deferred("_collect_spots")


func _collect_spots() -> void:
	_spots = []
	var root := get_tree().current_scene
	if root == null:
		return
	for node in get_tree().get_nodes_in_group("examine_spots"):
		if node is Area2D and root.is_ancestor_of(node):
			_spots.append(node)


func _physics_process(_delta: float) -> void:
	if _open_spot != null and not _open_spot.player_inside:
		_close()
	prompt.visible = _open_spot == null and _nearby_spot() != null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("examine"):
		if _open_spot != null:
			_close()
			get_viewport().set_input_as_handled()
		else:
			var spot := _nearby_spot()
			if spot != null:
				_open(spot)
				get_viewport().set_input_as_handled()
		return
	var mouse := event as InputEventMouseButton
	var clicked := mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	if not clicked:
		return
	if _touch_move != null and _touch_move.covers(mouse.position):
		return
	if _open_spot != null:
		_close()
		get_viewport().set_input_as_handled()
		return
	var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * mouse.position
	for spot in _spots:
		if spot.player_inside and spot.contains_point(world):
			_open(spot)
			get_viewport().set_input_as_handled()
			return


## True when a left click at screen_pos should open or close the examine card
## instead of setting a walk destination. The player asks before click-to-move.
func handles_click(screen_pos: Vector2) -> bool:
	if _open_spot != null:
		return true
	var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	for spot in _spots:
		if spot.player_inside and spot.contains_point(world):
			return true
	return false


func _nearby_spot() -> Area2D:
	var player := _player()
	if player == null:
		return null
	var nearest: Area2D = null
	var best := INF
	for spot in _spots:
		if not spot.player_inside:
			continue
		var d := player.global_position.distance_squared_to(spot.global_position)
		if d < best:
			best = d
			nearest = spot
	return nearest


func _player() -> CharacterBody2D:
	var root := get_tree().current_scene
	if root == null:
		return null
	return root.get_node_or_null("Player") as CharacterBody2D


func _open(spot: Area2D) -> void:
	_open_spot = spot
	title_label.text = spot.spot_title
	text_label.text = spot.spot_text
	prompt.visible = false
	card.visible = true


func _close() -> void:
	_open_spot = null
	card.visible = false
