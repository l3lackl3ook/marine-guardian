class_name Tread
extends MultiMeshInstance3D

## What a step does to the ground it lands on: a print in the sand that the
## wind and the tide take away, a ring in the water, and a sound.

const PRINTS := 240
const SHOE := Vector2(0.115, 0.30)
const PAW := Vector2(0.055, 0.062)
enum Sole { SHOE, PAW }

static var here: Tread

var _next := 0
var _water: BayWater
var _world: Node


static func lay(world: Node3D, water: BayWater) -> Tread:
	var made := Tread.new()
	made.name = "Tread"
	made._water = water
	made._world = world
	world.add_child(made)
	here = made
	return made


func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	quad.subdivide_depth = 1
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = true
	made.mesh = quad
	made.instance_count = PRINTS
	for i in PRINTS:
		made.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 50.0))
	multimesh = made
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/footprint.gdshader")
	material_override = ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-90, -9, -90), Vector3(180, 12, 180))


## `heard` is null for steps too far away to matter to the player's ear.
func step(left: bool, at: Vector3, normal: Vector3, on: Object, yaw: float, sole := Sole.SHOE, loud := 0.0, heard := false) -> void:
	var depth := _water.height_at(at.x, at.z) - at.y if _water else -1.0
	var what := Footing.kind(on, _world, at)
	if depth > 0.03:
		_water.ripple(at, clampf(0.10 + depth * 0.35, 0.10, 0.34))
		if heard:
			AudioManager.play_sfx_path(Footing.sound("wade"), lerpf(-22.0, -12.0, clampf(depth, 0.0, 1.0)) + loud, 0.08)
		return
	if what == Footing.Kind.SAND or what == Footing.Kind.WET_SAND:
		_print(left, at, normal, yaw, sole, 1.0 if what == Footing.Kind.WET_SAND else 0.78)
	if heard:
		AudioManager.play_sfx_path(Footing.sound(Footing.SOUND[what]), -17.0 + loud, 0.10)


func _print(left: bool, at: Vector3, normal: Vector3, yaw: float, sole: Sole, deep: float) -> void:
	var size := PAW if sole == Sole.PAW else SHOE
	var lie := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, yaw)
	multimesh.set_instance_transform(_next, Transform3D(lie * Basis.from_scale(Vector3(size.x, 1.0, size.y)), at + normal * 0.006 + lie * Vector3(0, 0, -0.06 if sole != Sole.PAW else 0.0)))
	multimesh.set_instance_custom_data(_next, Color(Sea.clock, 1.0 if left else 0.0, float(sole), deep))
	_next = (_next + 1) % PRINTS
