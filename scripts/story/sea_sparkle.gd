class_name SeaSparkle
extends MeshInstance3D

## The blue light on the water. Only visible in the dark.

var full_strength := 1.0

var _materials: Array[ShaderMaterial] = []


static func create(area: Vector2, traces_net: bool) -> SeaSparkle:
	var made := SeaSparkle.new()
	var plane := PlaneMesh.new()
	plane.size = area
	made.mesh = plane
	var grain := NoiseTexture2D.new()
	grain.seamless = true
	grain.width = 256
	grain.height = 256
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	grain.noise = noise
	made.material_override = made._shine(preload("res://shaders/sea_sparkle.gdshader"), grain)
	made._materials[0].set_shader_parameter("mesh_lines", 1.0 if traces_net else 0.0)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if traces_net:
		var dome := MeshInstance3D.new()
		var upright := QuadMesh.new()
		upright.size = Vector2(area.x * 1.5, 9.0)
		upright.center_offset.y = 4.5
		dome.mesh = upright
		dome.material_override = made._shine(preload("res://shaders/sea_glow.gdshader"), grain)
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dome.extra_cull_margin = area.x
		made.add_child(dome)
	return made


func _shine(shader: Shader, grain: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = 1
	material.set_shader_parameter("noise", grain)
	_materials.append(material)
	return material


func _process(_delta: float) -> void:
	var dark := DaySky.darkness(GameManager.time_of_day)
	visible = dark > 0.01
	for material in _materials:
		material.set_shader_parameter("strength", dark * full_strength)
