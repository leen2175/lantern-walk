extends Area2D

## Shown when the player reaches this door. This version ends there.
@onready var message: CanvasItem = %Message


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body is CharacterBody2D:
		return
	message.visible = true
	set_deferred("monitoring", false)
	if body.has_method("stop_moving"):
		body.call("stop_moving")
