class_name StoryMark
extends Node3D

## A small gold drop that floats over the next thing to do. It fades when Khem
## stands next to it, so it never covers a face.

const NEAR := 2.6
const COLOUR := Color(1.0, 0.80, 0.34)

var _target: Node3D
var _drop: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	add_to_group("map_marker")
	set_meta("map_color", COLOUR)
	set_meta("map_goal", true)
	_drop = MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = 0.11
	shape.height = 0.34
	shape.radial_segments = 4
	shape.rings = 1
	_drop.mesh = shape
	_material = StandardMaterial3D.new()
	_material.albedo_color = COLOUR
	_material.emission_enabled = true
	_material.emission = COLOUR
	_material.emission_energy_multiplier = 0.9
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.disable_fog = true
	_drop.material_override = _material
	_drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drop)


func follow(target: Node3D) -> void:
	_target = target


func _process(_delta: float) -> void:
	if _target:
		if not is_instance_valid(_target):
			return
		var lift := 0.75 if _target is StorySpot else 2.15
		global_position = _target.global_position + Vector3.UP * lift
	var seconds := Time.get_ticks_msec() * 0.001
	_drop.position.y = 0.0 if Settings.reduced_motion else sin(seconds * 2.2) * 0.07
	_drop.rotation.y = 0.0 if Settings.reduced_motion else seconds * 1.1
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var far := camera.global_position.distance_to(global_position)
	_drop.scale = Vector3.ONE * clampf(far / 9.0, 1.0, 9.0)
	_material.albedo_color.a = clampf((far - NEAR) / 1.5, 0.0, 1.0)
