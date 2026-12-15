extends Area2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body.has_method("pick_up_key"):
		return
	body.pick_up_key()
	queue_free()
