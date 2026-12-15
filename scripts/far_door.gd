extends Area2D

## Shown when the player reaches this door while carrying the key.
const ENDING_TEXT := "走到了门口。这一版到这里结束。"
## Shown on the same card when the door is reached without the key.
const HINT_TEXT := "还要先找到钥匙。"

@onready var message: CanvasItem = %Message
@onready var label: Label = %Label


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if not body is CharacterBody2D:
		return
	if body.get("has_key"):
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
