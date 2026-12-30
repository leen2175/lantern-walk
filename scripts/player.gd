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
const _BEHIND_Z := 0
const _FOOT_SLACK := 2.0
const _SILHOUETTE_Z := 4
const _SILHOUETTE := Color(1.0, 0.94, 0.76, 0.58)
const _OPAQUE := 0.2
const _SILHOUETTE_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0, 0.94, 0.76, 0.58);
void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(tint.rgb, tint.a * a);
}
"""

@onready var _body: Sprite2D = $Body
var _silhouette: Sprite2D
var _texture_images: Dictionary = {}
var _landmarks_ready := false

func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	_last_pos = global_position
	_ensure_silhouette()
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
## Behind that foot, the building covers the figure and a faint silhouette marks the spot.
## Gates, the paifang, and the covered corridor stay out of this sort so walk-through
## spaces remain readable.
func _sort_against_landmarks() -> void:
	z_index = _BEHIND_Z
	var hidden := false
	var courtyard := get_parent().get_node_or_null("Courtyard")
	if courtyard == null or _body == null or _body.texture == null:
		_set_occluded(false)
		return
	_prepare_landmarks(courtyard)
	var feet_y := global_position.y + _collision_half_height()
	var figure := _sprite_rect(_body)
	var in_front := false
	for sprite in _landmark_sprites(courtyard):
		if sprite.texture == null or not sprite.visible:
			continue
		if not _sprite_rect(sprite).intersects(figure):
			continue
		if feet_y + _FOOT_SLACK >= _landmark_foot_y(courtyard, sprite):
			in_front = true
		elif _opaque_overlap(_body, sprite):
			hidden = true
	if in_front:
		z_index = _FRONT_Z
		hidden = false
	_set_occluded(hidden)


func _prepare_landmarks(courtyard: Node) -> void:
	if _landmarks_ready:
		return
	for sprite in _landmark_sprites(courtyard):
		if sprite.z_index < _LANDMARK_Z:
			sprite.z_index = _LANDMARK_Z
	_landmarks_ready = true


func _landmark_sprites(courtyard: Node) -> Array[Sprite2D]:
	var found: Array[Sprite2D] = []
	_collect_landmarks(courtyard, found)
	return found


func _collect_landmarks(node: Node, found: Array[Sprite2D]) -> void:
	for child in node.get_children():
		var sprite := child as Sprite2D
		if sprite != null and _is_building_sprite(sprite):
			found.append(sprite)
		elif child.get_child_count() > 0:
			_collect_landmarks(child, found)


func _is_building_sprite(sprite: Sprite2D) -> bool:
	var node_name := String(sprite.name)
	if not node_name.ends_with("Visual"):
		return false
	var base := node_name.trim_suffix("Visual")
	if base.begins_with("Stone") and not base.ends_with("Pavilion"):
		return false
	return base.ends_with("Hall") or base.ends_with("Tower") or base.ends_with("Pavilion")


func _ensure_silhouette() -> void:
	if _silhouette != null or _body == null:
		return
	_silhouette = Sprite2D.new()
	_silhouette.name = "Silhouette"
	_silhouette.texture = _body.texture
	_silhouette.texture_filter = _body.texture_filter
	_silhouette.centered = _body.centered
	_silhouette.modulate = Color.WHITE
	# Dark clothing vanishes on a roof at night, so the hidden pose is a pale outline.
	var shader := Shader.new()
	shader.code = _SILHOUETTE_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tint", _SILHOUETTE)
	_silhouette.material = material
	_silhouette.z_as_relative = false
	_silhouette.z_index = _SILHOUETTE_Z
	_silhouette.visible = false
	add_child(_silhouette)


func _set_occluded(hidden: bool) -> void:
	_ensure_silhouette()
	if _body:
		_body.visible = not hidden
	if _silhouette == null:
		return
	_silhouette.visible = hidden
	if hidden and _body:
		_silhouette.texture = _body.texture
		_silhouette.flip_h = _body.flip_h
		_silhouette.position = _body.position


func _opaque_overlap(figure: Sprite2D, building: Sprite2D) -> bool:
	var hit := _sprite_rect(figure).intersection(_sprite_rect(building))
	if hit.size.x <= 0.0 or hit.size.y <= 0.0:
		return false
	var figure_image := _texture_image(figure.texture)
	var building_image := _texture_image(building.texture)
	if figure_image == null or building_image == null:
		return true
	var y := hit.position.y
	while y < hit.end.y:
		var x := hit.position.x
		while x < hit.end.x:
			var point := Vector2(x, y)
			if _opaque_at(figure, figure_image, point) and _opaque_at(building, building_image, point):
				return true
			x += 2.0
		y += 2.0
	return false


func _texture_image(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var key := texture.get_rid()
	if _texture_images.has(key):
		return _texture_images[key]
	var image := texture.get_image()
	if image != null and image.is_compressed():
		image.decompress()
	_texture_images[key] = image
	return image


func _opaque_at(sprite: Sprite2D, image: Image, world: Vector2) -> bool:
	var local := sprite.to_local(world)
	var size := sprite.texture.get_size()
	if sprite.centered:
		local += size * 0.5
	var scale := sprite.scale.abs()
	if scale.x != 0.0:
		local.x /= scale.x
	if scale.y != 0.0:
		local.y /= scale.y
	var px := int(floor(local.x))
	var py := int(floor(local.y))
	if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
		return false
	return image.get_pixel(px, py).a >= _OPAQUE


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
