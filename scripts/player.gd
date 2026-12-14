extends CharacterBody2D

## Pixels per second. Diagonal input is normalized, so it is not faster.
@export var speed: float = 200.0

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING

func _physics_process(_delta: float) -> void:
	# get_vector returns a unit vector, including when two axes are held.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()
