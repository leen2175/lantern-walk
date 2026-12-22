extends CharacterBody2D

signal key_picked_up

## Pixels per second. Diagonal input is normalized, so it is not faster.
@export var speed: float = 200.0

## False once the far door ends this version. Movement input is ignored.
var _can_move := true

## True after the courtyard key is picked up. The far door ends the walk only then.
var has_key := false

@onready var _touch_move := get_node_or_null("../UI/TouchMove")

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING

func stop_moving() -> void:
	_can_move = false
	velocity = Vector2.ZERO


func pick_up_key() -> void:
	if has_key:
		return
	has_key = true
	$KeyPickupSound.play()
	key_picked_up.emit()

func _physics_process(_delta: float) -> void:
	if not _can_move:
		return
	# get_vector returns a unit vector, including when two axes are held.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _touch_move and _touch_move.direction != Vector2.ZERO:
		direction = _touch_move.direction
	velocity = direction * speed
	move_and_slide()
