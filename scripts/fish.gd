extends Node3D

## A reef animal that can be photographed. It always swims the way it points,
## turning in a curve, and shies away from a diver who gets too close.
## Set species_id and position before add_child.

const TURN := 1.9
const SHY := 1.15

@export var species_id: String = "clownfish"
@export var wander_radius: float = 6.0
@export var swim_speed: float = 0.9

## Lowest and highest water it may use, in world height.
var bed := Callable()
var ceiling := -1.2

var _home: Vector3
var _target: Vector3
var _model: Node3D
var _yaw := 0.0
var _pitch := 0.0
var _pace := 0.0
var _dart := 0.0
var _retarget := 0.0
var _sway: ShaderMaterial


func _ready() -> void:
	add_to_group("fish")
	_home = global_position
	_yaw = randf() * TAU
	_pace = swim_speed
	var data: Dictionary = GameManager.SPECIES[species_id]
	_model = (load(data["model"]) as PackedScene).instantiate()
	add_child(_model)
	_model.rotation_degrees.y = data.get("yaw", 0.0)
	var box := ModelUtils._get_combined_aabb(_model)
	_model.scale *= float(data["length"]) / maxf(box.size.z, box.size.x)
	_sway = FishSway.dress(_model, data.get("flaps", false), data.get("yaw", 0.0) != 0.0)
	_pick_target()


func _process(delta: float) -> void:
	_retarget -= delta
	_dart = move_toward(_dart, 0.0, delta * 0.7)
	_shy_away()
	if _retarget <= 0.0 or global_position.distance_to(_target) < 0.7:
		_pick_target()
	var way := _target - global_position
	var wanted_yaw := atan2(-way.x, -way.z)
	var turn := clampf(angle_difference(_yaw, wanted_yaw), -1.0, 1.0)
	_yaw += turn * TURN * (1.0 + _dart) * delta
	var climb := atan2(way.y, Vector2(way.x, way.z).length())
	_pitch = lerpf(_pitch, clampf(climb, -0.5, 0.5), 1.0 - exp(-2.0 * delta))
	var pace := swim_speed * (1.0 + _dart * 2.2) * clampf(1.2 - absf(turn) * 0.7, 0.4, 1.0)
	_pace = lerpf(_pace, pace, 1.0 - exp(-3.0 * delta))
	basis = Basis.from_euler(Vector3(_pitch, _yaw, -turn * 0.25))
	global_position += (-basis.z * _pace + Sea.current(global_position) * 0.6) * delta
	if bed.is_valid():
		global_position.y = clampf(global_position.y, float(bed.call(global_position)) + 0.45, ceiling)
	_sway.set_shader_parameter("effort", clampf(_pace / maxf(swim_speed, 0.1), 0.5, 2.6))


func _shy_away() -> void:
	var diver := GameManager.active_avatar as Node3D
	if _dart > 0.2 or not is_instance_valid(diver):
		return
	var gap := global_position - (diver.global_position + Vector3.UP * 1.1)
	if gap.length() < SHY:
		_dart = 1.0
		_target = global_position + Vector3(gap.x, gap.y * 0.3, gap.z).normalized() * 4.0
		_retarget = 1.8


func _pick_target() -> void:
	_retarget = randf_range(3.5, 7.0)
	var way := Vector2.from_angle(randf() * TAU) * wander_radius * sqrt(randf())
	_target = _home + Vector3(way.x, randf_range(-0.3, 0.35) * wander_radius, way.y)


func get_species_id() -> String:
	return species_id


func on_photographed() -> void:
	_dart = 0.6
	_pick_target()
