class_name FishSway

## Swims a still fish model by bending it: a wave that grows toward the tail,
## or for a turtle a slow beat of the flippers.

const SHADER := preload("res://shaders/fish_sway.gdshader")


## Dresses every mesh of `model` and returns the one material they share.
static func dress(model: Node3D, flaps: bool, reversed: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("phase", randf() * TAU)
	material.set_shader_parameter("flaps", flaps)
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var source := mesh.get_active_material(0) as BaseMaterial3D
		var box := mesh.get_aabb()
		material.set_shader_parameter("nose", box.end.z if reversed else box.position.z)
		material.set_shader_parameter("tail", box.position.z if reversed else box.end.z)
		material.set_shader_parameter("half_width", maxf(box.end.x, -box.position.x))
		if source:
			material.set_shader_parameter("tint", source.albedo_color)
			material.set_shader_parameter("skin", source.albedo_texture)
			material.set_shader_parameter("has_skin", source.albedo_texture != null)
			material.set_shader_parameter("vertex_paint", source.vertex_color_use_as_albedo)
		mesh.material_override = material
	return material
