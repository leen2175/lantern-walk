extends PointLight2D

## Decorative garden lamp. Kept small and weak so the handheld lantern
## still finds the unlit key, and so shadow clues stay readable.

const _TEXTURE_SIZE := 128
const _RADIUS := 26.0


func _ready() -> void:
	energy = 0.18
	color = Color(1.0, 0.82, 0.55, 1)
	shadow_enabled = false
	texture_scale = (_RADIUS * 2.0) / float(_TEXTURE_SIZE)
	if texture != null:
		return
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([
		Color(1, 1, 1, 1),
		Color(1, 1, 1, 0.28),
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
