extends Area2D

## Shown when the player reaches this door while carrying the key.
const ENDING_TEXT := "六个庭院都走完了。这一版到这里结束。"
## Shown on the same card when the door is reached without the key.
const HINT_TEXT := "还要先找到钥匙。"
const RESTART_TEXT := "重新开始"
const FIRST_SCENE := "res://scenes/main.tscn"

@export_file("*.tscn") var next_scene_file: String

@onready var message: CanvasItem = %Message
@onready var label: Label = %Label
@onready var restart_label: Label = %Restart
@onready var card: Control = %Message.get_node("Card")
var _advancing := false
var _ended := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	card.gui_input.connect(_on_card_gui_input)
	restart_label.text = RESTART_TEXT
	restart_label.visible = false


func _on_body_entered(body: Node2D) -> void:
	if not body is CharacterBody2D or _advancing:
		return
	if body.get("has_key"):
		if not next_scene_file.is_empty():
			_advancing = true
			call_deferred("_advance")
			return
		label.text = ENDING_TEXT
		restart_label.visible = true
		message.visible = true
		_ended = true
		set_deferred("monitoring", false)
		if body.has_method("stop_moving"):
			body.call("stop_moving")
		return
	restart_label.visible = false
	label.text = HINT_TEXT
	message.visible = true


func _on_body_exited(body: Node2D) -> void:
	if not body is CharacterBody2D:
		return
	if body.get("has_key"):
		return
	message.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _ended or _advancing:
		return
	if event.is_action_pressed("ui_accept"):
		var viewport := get_viewport()
		_restart()
		if viewport:
			viewport.set_input_as_handled()


func _on_card_gui_input(event: InputEvent) -> void:
	if not _ended or _advancing:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var tapped: bool = event is InputEventScreenTouch and event.pressed
	if clicked or tapped:
		_restart()
		card.accept_event()


func _restart() -> void:
	if _advancing:
		return
	_advancing = true
	var result := get_tree().change_scene_to_file(FIRST_SCENE)
	if result != OK:
		_advancing = false
		push_error("Could not restart from the first courtyard")


func _advance() -> void:
	var result := get_tree().change_scene_to_file(next_scene_file)
	if result != OK:
		_advancing = false
		push_error("Could not open courtyard: %s" % next_scene_file)
