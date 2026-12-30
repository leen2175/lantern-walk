extends Area2D

## A point of interest the player can examine. The collision shape marks where the
## player stands to examine it; the target is the thing clicked or tapped on.

@export var spot_title := ""
@export var spot_text := ""
@export_node_path("Sprite2D", "CollisionShape2D") var target_path: NodePath

## True while the player stands inside the trigger shape.
var player_inside := false

@onready var _target: Node2D = get_node_or_null(target_path)


func _ready() -> void:
	add_to_group("examine_spots")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D:
		player_inside = true


func _on_body_exited(body: Node2D) -> void:
	if body is CharacterBody2D:
		player_inside = false


## Whether a world-space click or tap lands on the examined thing itself.
func contains_point(world_pos: Vector2) -> bool:
	if _target is Sprite2D:
		return _sprite_rect(_target).has_point(world_pos)
	if _target is CollisionShape2D:
		var shape := _target as CollisionShape2D
		if shape.shape is RectangleShape2D:
			var half: Vector2 = (shape.shape as RectangleShape2D).size * 0.5
			return Rect2(shape.global_position - half, half * 2.0).has_point(world_pos)
	return false


func _sprite_rect(sprite: Sprite2D) -> Rect2:
	if sprite.texture == null:
		return Rect2()
	var size := sprite.texture.get_size() * sprite.scale.abs()
	var origin := sprite.global_position
	if sprite.centered:
		origin -= size * 0.5
	return Rect2(origin, size)
