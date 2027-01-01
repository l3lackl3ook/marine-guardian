class_name Wake
extends MeshInstance3D

## Foam a hull leaves behind. Ribs are laid at the stern while it moves, spread
## outward, ride the same waves as the hull and fade.

const LIFE := 6.5
const GAP := 0.55
const RIBS := 90
## Metres per second the two arms run apart.
const SPREAD := 0.62

class Rib:
	var at: Vector2
	var side: Vector2
	var born: float
	var force: float
	var half: float
	var joined: bool

var level := 0.0

var _ribs: Array[Rib] = []
var _drawn := ImmediateMesh.new()
var _joined := false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _drawn
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-4000, -4, -4000), Vector3(8000, 8, 8000))
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://shaders/wake.gdshader")
	foam.render_priority = 1
	foam.set_shader_parameter("froth", _noise())
	material_override = foam


## Call every step with the middle of the stern, the way the hull points, half
## its beam and 0..1 of how hard it churns the water.
func trail(stern: Vector3, yaw: float, half_beam: float, force: float) -> void:
	if force < 0.04:
		_joined = false
		return
	var at := Vector2(stern.x, stern.z)
	if _joined and not _ribs.is_empty() and _ribs.back().at.distance_to(at) < GAP:
		return
	var rib := Rib.new()
	rib.at = at
	rib.side = Vector2(cos(yaw), -sin(yaw))
	rib.born = Sea.clock
	rib.force = force
	rib.half = half_beam
	rib.joined = _joined
	_ribs.append(rib)
	_joined = true
	if _ribs.size() > RIBS:
		_ribs.pop_front()


func _process(_delta: float) -> void:
	while not _ribs.is_empty() and Sea.clock - _ribs[0].born > LIFE:
		_ribs.pop_front()
	_drawn.clear_surfaces()
	if _ribs.size() < 2:
		return
	_drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, _ribs.size()):
		if _ribs[i].joined:
			for strip in 4:
				_corner(_ribs[i - 1], strip)
				_corner(_ribs[i], strip)
				_corner(_ribs[i - 1], strip + 1)
				_corner(_ribs[i - 1], strip + 1)
				_corner(_ribs[i], strip)
				_corner(_ribs[i], strip + 1)
	_drawn.surface_end()


func _corner(rib: Rib, place: int) -> void:
	var across := (place - 2) * 0.5
	var age := Sea.clock - rib.born
	var wide := rib.half + age * SPREAD * (0.35 + 0.65 * rib.force)
	var at := rib.at + rib.side * across * wide
	_drawn.surface_set_color(Color(age / LIFE, rib.force, 0.0))
	_drawn.surface_set_uv(Vector2(across, 0.0))
	_drawn.surface_add_vertex(Vector3(at.x, level, at.y))


static func _noise() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.024
	noise.fractal_octaves = 4
	var made := NoiseTexture2D.new()
	made.width = 256
	made.height = 256
	made.seamless = true
	made.noise = noise
	return made
