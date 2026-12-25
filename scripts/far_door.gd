extends Area2D

## Shown when the player reaches this door while carrying the key.
const ENDING_TEXT := "六个庭院都走完了。这一版到这里结束。"
## Shown on the same card when the door is reached without the key.
const HINT_TEXT := "还要先找到钥匙。"

@export_file("*.tscn") var next_scene_file: String

@onready var message: CanvasItem = %Message
@onready var label: Label = %Label
var _advancing := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if not body is CharacterBody2D or _advancing:
		return
	if body.get("has_key"):
		if not next_scene_file.is_empty():
			_advancing = true
			call_deferred("_advance")
			return
		label.text = ENDING_TEXT
		message.visible = true
		set_deferred("monitoring", false)
		if body.has_method("stop_moving"):
			body.call("stop_moving")
		return
	label.text = HINT_TEXT
	message.visible = true


func _on_body_exited(body: Node2D) -> void:
	if not body is CharacterBody2D:
		return
	if body.get("has_key"):
		return
	message.visible = false


func _advance() -> void:
	var result := get_tree().change_scene_to_file(next_scene_file)
	if result != OK:
		_advancing = false
		push_error("Could not open courtyard: %s" % next_scene_file)
