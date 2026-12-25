extends Node2D

const RADIUS := 86.0
var direction := Vector2.ZERO
var _finger := -1
var _mouse := false


func covers(screen_pos: Vector2) -> bool:
	return visible and screen_pos.distance_to(position) <= RADIUS


func _ready() -> void:
	visible = DisplayServer.is_touchscreen_available()
	get_viewport().size_changed.connect(_place)
	_place()


func _place() -> void:
	position = Vector2(135, get_viewport_rect().size.y - 110)
	_release()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1 and event.position.distance_to(position) <= RADIUS:
			_finger = event.index
			_steer(event.position)
			get_viewport().set_input_as_handled()
		elif event.index == _finger and (not event.pressed or event.canceled):
			_release()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _finger:
		_steer(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _finger == -1 and not _mouse and covers(event.position):
			_mouse = true
			_steer(event.position)
			get_viewport().set_input_as_handled()
		elif _mouse and not event.pressed:
			_release()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _mouse:
		_steer(event.position)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_release()


func _steer(at: Vector2) -> void:
	var offset := at - position
	direction = Vector2.ZERO if offset.length() < 12 else (offset / (RADIUS * 0.6)).limit_length()
	queue_redraw()


func _release() -> void:
	_finger = -1
	_mouse = false
	direction = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, Color(0.12, 0.10, 0.08, 0.78), true, -1, true)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 64, Color(0.84, 0.69, 0.44, 0.75), 2, true)
	for arrow in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var tip: Vector2 = arrow * 70
		var side: Vector2 = arrow.orthogonal() * 6
		draw_colored_polygon(PackedVector2Array([tip, tip - arrow * 9 + side, tip - arrow * 9 - side]), Color(0.96, 0.82, 0.54, 0.85))
	draw_circle(direction * 50, 25, Color(0.87, 0.72, 0.47, 0.92), true, -1, true)
