class_name SoftDot

## The round soft speck that spray, bubbles, silt and motes are drawn with.

static var _round: GradientTexture2D


static func texture() -> GradientTexture2D:
	if _round == null:
		var fade := Gradient.new()
		fade.set_offset(0, 0.0)
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_offset(1, 1.0)
		fade.set_color(1, Color(1, 1, 1, 0))
		fade.add_point(0.45, Color(1, 1, 1, 0.62))
		_round = GradientTexture2D.new()
		_round.gradient = fade
		_round.fill = GradientTexture2D.FILL_RADIAL
		_round.fill_from = Vector2(0.5, 0.5)
		_round.fill_to = Vector2(1.0, 0.5)
		_round.width = 64
		_round.height = 64
	return _round


## Particles tinted by their own colour ramp. `lit` ones darken in the shade.
static func material(tint: Color, lit := true) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = tint
	made.albedo_texture = texture()
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	made.vertex_color_use_as_albedo = true
	made.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
	made.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	made.proximity_fade_enabled = true
	made.proximity_fade_distance = 0.25
	made.disable_receive_shadows = true
	return made
