extends CharacterBody2D

signal key_picked_up

## Pixels per second. Diagonal input is normalized, so it is not faster.
@export var speed: float = 200.0

## False once the far door ends this version. Movement input is ignored.
var _can_move := true

## True after the courtyard key is picked up. The far door ends the walk only then.
var has_key := false

@onready var _touch_move := get_node_or_null("../UI/TouchMove")
@onready var _examine := get_node_or_null("../UI/Examine")

const WalkGrid := preload("res://scripts/walk_grid.gd")
var _grid = WalkGrid.new()
var _path := PackedVector2Array()
var _path_i := 0
var _stuck_frames := 0
var _last_pos := Vector2.ZERO

## Tall landmark art uses z_index 2. Draw the player above it when standing at the feet.
const _LANDMARK_Z := 2
const _FRONT_Z := 3
const _FOOT_SLACK := 2.0

@onready var _body: Sprite2D = $Body

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	_last_pos = global_position
	call_deferred("_build_grid")


func _build_grid() -> void:
	await get_tree().physics_frame
	_grid.build(self)


func stop_moving() -> void:
	_can_move = false
	_clear_path()
	velocity = Vector2.ZERO


func pick_up_key() -> void:
	if has_key:
		return
	has_key = true
	$KeyPickupSound.play()
	key_picked_up.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _can_move:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _touch_move and _touch_move.covers(event.position):
			return
		if _examine and _examine.handles_click(event.position):
			return
		var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * event.position
		_set_click_destination(world)
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if not _can_move:
		return
	# get_vector returns a unit vector, including when two axes are held.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _touch_move and _touch_move.direction != Vector2.ZERO:
		direction = _touch_move.direction
	# Keyboard or joystick cancels a click destination instead of fighting it.
	if direction != Vector2.ZERO:
		_clear_path()
		velocity = direction * speed
	elif _path_i < _path.size():
		velocity = _follow_path()
	else:
		velocity = Vector2.ZERO
	# Face the travel direction; a standstill or vertical-only move keeps the last facing.
	if velocity.x < 0.0:
		_body.flip_h = true
	elif velocity.x > 0.0:
		_body.flip_h = false
	move_and_slide()
	_watch_stuck()
	_sort_against_landmarks()


func _process(_delta: float) -> void:
	_sort_against_landmarks()


## Front-elevation halls sit on a short foot collision, so the figure overlaps the picture.
## Compare feet, not sprite centers: stand at or below the building foot and draw in front.
func _sort_against_landmarks() -> void:
	z_index = 0
	var courtyard := get_parent().get_node_or_null("Courtyard")
	if courtyard == null or _body == null or _body.texture == null:
		return
	var feet_y := global_position.y + _collision_half_height()
	var figure := _sprite_rect(_body)
	for node in courtyard.get_children():
		var sprite := node as Sprite2D
		if sprite == null or sprite.z_index < _LANDMARK_Z or sprite.texture == null:
			continue
		if not _sprite_rect(sprite).intersects(figure):
			continue
		if feet_y + _FOOT_SLACK >= _landmark_foot_y(courtyard, sprite):
			z_index = maxi(_FRONT_Z, sprite.z_index + 1)
			return


func _collision_half_height() -> float:
	var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision and collision.shape is RectangleShape2D:
		return (collision.shape as RectangleShape2D).size.y * 0.5
	return 14.0


func _sprite_rect(sprite: Sprite2D) -> Rect2:
	var size := sprite.texture.get_size() * sprite.scale.abs()
	var origin := sprite.global_position
	if sprite.centered:
		origin -= size * 0.5
	return Rect2(origin, size)


func _landmark_foot_y(courtyard: Node, sprite: Sprite2D) -> float:
	var base := String(sprite.name).trim_suffix("Visual")
	var shape_node := courtyard.get_node_or_null("Obstacles/%s" % base) as CollisionShape2D
	if shape_node and shape_node.shape is RectangleShape2D:
		return shape_node.global_position.y + (shape_node.shape as RectangleShape2D).size.y * 0.5
	return _sprite_rect(sprite).end.y


func _set_click_destination(world: Vector2) -> void:
	if not _grid.ready:
		_grid.build(self)
	_path = _grid.path_toward(global_position, world)
	_path_i = 0
	_stuck_frames = 0
	_skip_reached()


func _follow_path() -> Vector2:
	_skip_reached()
	if _path_i >= _path.size():
		return Vector2.ZERO
	var offset := _path[_path_i] - global_position
	return offset.normalized() * speed


func _skip_reached() -> void:
	while _path_i < _path.size() and global_position.distance_to(_path[_path_i]) <= WalkGrid.ARRIVE:
		_path_i += 1


func _clear_path() -> void:
	_path = PackedVector2Array()
	_path_i = 0
	_stuck_frames = 0


func _watch_stuck() -> void:
	if _path_i >= _path.size():
		_stuck_frames = 0
		_last_pos = global_position
		return
	if global_position.distance_to(_last_pos) < 0.4:
		_stuck_frames += 1
	else:
		_stuck_frames = 0
	_last_pos = global_position
	# shortcut: stop if a path snags on a corner, rebuild the grid only if levels start moving obstacles
	if _stuck_frames >= 24:
		_clear_path()
		velocity = Vector2.ZERO
