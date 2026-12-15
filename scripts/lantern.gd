extends PointLight2D

const _TEXTURE_SIZE := 256

## Radius of the lit circle, in pixels. Outside it the night stays dark.
## Kept small on purpose: the light covers the player, not the whole yard.
## Brightness is this node's Energy, flame tint is Color.
## Darkness outside the circle is the Night node's Color.
@export_range(32.0, 800.0, 1.0, "or_greater") var radius: float = 160.0:
	set(value):
		radius = maxf(value, 1.0)
		_apply_radius()


## Where the light sits before a horizontal flip of the player sprite.
var _hand := Vector2.ZERO

@onready var _body: Sprite2D = $"../Body"


func _ready() -> void:
	# Scene position is the lantern in the hand. A flipped sprite mirrors it.
	_hand = position
	_build_texture()
	_apply_radius()
	_place_in_hand()


func _process(_delta: float) -> void:
	_place_in_hand()


func _place_in_hand() -> void:
	# flip_h and a negative scale each mirror the sprite; together they cancel.
	var flipped := _body.flip_h != (_body.scale.x < 0.0)
	position = Vector2(-_hand.x if flipped else _hand.x, _hand.y)


func _apply_radius() -> void:
	# The radial falloff reaches darkness at the texture edge, so the lit
	# diameter is the texture size multiplied by texture_scale.
	texture_scale = (radius * 2.0) / float(_TEXTURE_SIZE)


func _build_texture() -> void:
	if texture is GradientTexture2D:
		return
	var gradient := Gradient.new()
	# Opaque white in the middle, fading to transparent. Add-mode lights use
	# texture rgb * alpha, so this is a soft circle rather than a hard square.
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1),
		Color(1, 1, 1, 0.55),
		Color(1, 1, 1, 0),
	])
	var falloff := GradientTexture2D.new()
	falloff.gradient = gradient
	falloff.width = _TEXTURE_SIZE
	falloff.height = _TEXTURE_SIZE
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.5, 0.5)
	falloff.fill_to = Vector2(1.0, 0.5)
	texture = falloff
	texture_filter = TEXTURE_FILTER_LINEAR
