class_name FishSchool
extends MultiMeshInstance3D

## A school that swims as one body. Every fish keeps its own place in it, rides
## the same current as the diver, and slips aside when he comes through. Behind
## him the gap closes again.

const TURN := 0.55
const FOLLOW := 1.7
const HURRY := 7.0
## Closer than this the fish begin to part, and at the inner radius they never
## stay.
const WARY := 2.6
const BODY := 0.75
const SPINE := Vector3(0.0, 1.0, 0.0)
const SHADER := preload("res://shaders/fish_sway.gdshader")

## Lowest and highest water it may use, in world height.
var bed := Callable()
var ceiling := -1.4

var _seat := PackedVector3Array()
var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _trait := PackedFloat32Array()
var _home := Vector3.ZERO
var _roam := 9.0
var _pace := 0.7
var _middle := Vector3.ZERO
var _yaw := 0.0
var _aim := Vector3.ZERO
var _aim_left := 0.0
var _time := 0.0


## `spread` is half the size of the school along, up and across its course.
static func release(world: Node3D, model_path: String, count: int, home: Vector3, spread: Vector3, roam: float, pace := 0.7, length := 0.26) -> FishSchool:
	var school := FishSchool.new()
	school._home = home
	school._middle = home
	school._roam = roam
	school._pace = pace
	school._fill(model_path, count, spread, length)
	world.add_child(school)
	return school


func _fill(model_path: String, count: int, spread: Vector3, length: float) -> void:
	var model := (load(model_path) as PackedScene).instantiate()
	var body := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var box := body.mesh.get_aabb()
	var size := length / box.size.z
	var skin := body.mesh.surface_get_material(0) as BaseMaterial3D
	var dress := ShaderMaterial.new()
	dress.shader = SHADER
	dress.set_shader_parameter("school", true)
	dress.set_shader_parameter("has_skin", true)
	dress.set_shader_parameter("skin", skin.albedo_texture)
	dress.set_shader_parameter("nose", box.position.z)
	dress.set_shader_parameter("tail", box.end.z)
	dress.set_shader_parameter("half_width", box.size.x * 0.5)
	material_override = dress
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_custom_data = true
	made.mesh = body.mesh
	made.instance_count = count
	multimesh = made
	model.free()
	for i in count:
		var way := Vector3(randfn(0.0, 0.42), randfn(0.0, 0.42), randfn(0.0, 0.42)).limit_length(1.0)
		_seat.append(Vector3(way.x * spread.z, way.y * spread.y, way.z * spread.x))
		_at.append(_home + _seat[i])
		_speed.append(Vector3.FORWARD * _pace)
		_trait.append(randf())
		made.set_instance_custom_data(i, Color(randf(), 1.0, 0.0, 0.0))
	set_meta("size", size)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_time += delta
	_lead(delta)
	custom_aabb = AABB(_middle - Vector3.ONE * 9.0, Vector3.ONE * 18.0)
	var frame := Basis(Vector3.UP, _yaw)
	var course := -frame.z * _pace
	var diver := GameManager.active_avatar as Node3D
	var near := is_instance_valid(diver) and diver.global_position.distance_to(_middle) < 14.0
	var him := diver.global_position + SPINE if near else Vector3.ZERO
	var going: Vector3 = diver.velocity if near and "velocity" in diver else Vector3.ZERO
	var size: float = get_meta("size")
	var follow := 1.0 - exp(-FOLLOW * delta)
	for i in _at.size():
		var own := _trait[i]
		var here := _at[i]
		var sway := Vector3(sin(_time * 0.7 + own * 21.0), sin(_time * 0.9 + own * 34.0) * 0.6, sin(_time * 0.6 + own * 13.0)) * 0.16
		var wanted := course + (_middle + frame * _seat[i] + sway - here) * 0.8
		var quick := follow
		if near:
			var gap := here - him
			var far := gap.length()
			if far < WARY:
				var fear := 1.0 - clampf((far - BODY) / (WARY - BODY), 0.0, 1.0)
				var out := gap / maxf(far, 0.05)
				out = (out - going.normalized() * out.dot(going.normalized()) * 0.6).normalized()
				wanted += out * (0.5 + 3.2 * fear) * fear
				quick = 1.0 - exp(-lerpf(FOLLOW, HURRY, fear) * delta)
		_speed[i] = _speed[i].lerp(wanted, quick)
		here += (_speed[i] + Sea.current(here) * 0.7) * delta
		if bed.is_valid():
			here.y = clampf(here.y, float(bed.call(here)) + 0.35, ceiling)
		_at[i] = here
		var way := _speed[i]
		way.y *= 0.6
		if way.length_squared() < 0.0004:
			way = course
		multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(way).scaled(Vector3.ONE * size * (0.85 + 0.3 * own)), here))
		multimesh.set_instance_custom_data(i, Color(own, clampf(_speed[i].length() / _pace, 0.6, 2.6), 0.0, 0.0))


## The middle of the school wanders in wide curves around its home.
func _lead(delta: float) -> void:
	_aim_left -= delta
	if _aim_left <= 0.0 or _middle.distance_to(_aim) < 1.5:
		_aim_left = randf_range(6.0, 12.0)
		var way := Vector2.from_angle(randf() * TAU) * _roam * sqrt(randf_range(0.2, 1.0))
		_aim = _home + Vector3(way.x, randf_range(-0.8, 0.8), way.y)
	var way := _aim - _middle
	_yaw += clampf(angle_difference(_yaw, atan2(-way.x, -way.z)), -1.0, 1.0) * TURN * delta
	_middle += (Vector3(-sin(_yaw), 0.0, -cos(_yaw)) * _pace + Vector3.UP * clampf(way.y, -0.15, 0.15)) * delta
