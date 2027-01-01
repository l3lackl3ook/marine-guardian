@tool
class_name BayWater
extends MeshInstance3D

## The sea, from the beach to the horizon. The mesh travels with the camera:
## its rings are fine around the viewer and wide far out, so one mesh carries
## both the waves under a hull and the distance.

const RINGS := 88
const SPOKES := 144
const REACH := 3200.0
const SPREAD := 7.0
## The mesh moves in whole steps, so that its points do not crawl over a wave.
const STEP := 4.0
## Circles running out from feet, hulls and drops that the shader can draw.
const RIPPLES := 24

var _ripples := PackedVector4Array()
var _next_ripple := 0


static func create() -> BayWater:
	var made := BayWater.new()
	made.mesh = _disc()
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.custom_aabb = AABB(Vector3(-REACH, -3, -REACH), Vector3(REACH * 2.0, 6, REACH * 2.0))
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/bay_water.gdshader")
	material.render_priority = -1
	material.set_shader_parameter("ripples_a", _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.022, 4, true, 6.0))
	material.set_shader_parameter("ripples_b", _noise(FastNoiseLite.TYPE_SIMPLEX, 0.034, 3, true, 5.0))
	material.set_shader_parameter("foam_noise", _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.030, 4, false))
	made.material_override = material
	return made


func _ready() -> void:
	add_to_group("sea_surface")
	_ripples.resize(RIPPLES)
	_ripples.fill(Vector4(0.0, 0.0, -100.0, 0.0))


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d() if not Engine.is_editor_hint() else null
	Sea.tick(delta, camera)
	if camera:
		var at := (camera.global_position / STEP).round() * STEP
		global_position = Vector3(at.x, global_position.y, at.z)


## Height of the drawn surface in the world.
func height_at(x: float, z: float) -> float:
	return global_position.y + Sea.height(x, z)


## A ring that runs outward from a foot, a drop or a hull.
func ripple(at: Vector3, strength: float) -> void:
	_ripples[_next_ripple] = Vector4(at.x, at.z, Sea.clock, strength)
	_next_ripple = (_next_ripple + 1) % RIPPLES
	(material_override as ShaderMaterial).set_shader_parameter("rings", _ripples)


static func _disc() -> ArrayMesh:
	var points := PackedVector3Array([Vector3.ZERO])
	var radius := 0.0
	for ring in RINGS:
		radius = REACH * (exp(SPREAD * float(ring + 1) / RINGS) - 1.0) / (exp(SPREAD) - 1.0)
		for spoke in SPOKES:
			var turn := TAU * spoke / SPOKES
			points.append(Vector3(cos(turn) * radius, 0.0, sin(turn) * radius))
	var faces := PackedInt32Array()
	for spoke in SPOKES:
		var next := (spoke + 1) % SPOKES
		faces.append_array([0, 1 + spoke, 1 + next])
		for ring in RINGS - 1:
			var a := 1 + ring * SPOKES + spoke
			var b := 1 + ring * SPOKES + next
			faces.append_array([a, a + SPOKES, b, b, a + SPOKES, b + SPOKES])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


static func _noise(kind: FastNoiseLite.NoiseType, frequency: float, octaves: int, normal: bool, bump := 1.0) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = kind
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	if kind == FastNoiseLite.TYPE_CELLULAR:
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var made := NoiseTexture2D.new()
	made.width = 512
	made.height = 512
	made.seamless = true
	made.as_normal_map = normal
	made.bump_strength = bump
	made.noise = noise
	return made
