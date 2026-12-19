extends Area2D

@export var spawn_positions: PackedVector2Array


func _ready() -> void:
	if not spawn_positions.is_empty():
		position = spawn_positions[randi_range(0, spawn_positions.size() - 1)]
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body.has_method("pick_up_key"):
		return
	body.pick_up_key()
	queue_free()
