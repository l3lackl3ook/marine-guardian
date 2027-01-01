class_name GazeModifier
extends SkeletonModifier3D

## Turns neck and head toward somebody who comes near, the way people notice
## company. The clip keeps playing underneath.

const YAW_LIMIT := deg_to_rad(58.0)
const PITCH_LIMIT := deg_to_rad(22.0)
const BEHIND := deg_to_rad(105.0)
const EASE := 5.0

## Who to look at, how far that matters, and how high above their origin.
var target: Node3D
var notice := 4.5
var eye_height := 1.55

var _yaw := 0.0
var _pitch := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var neck := skeleton.find_bone("Neck")
	var head := skeleton.find_bone("Head")
	if neck < 0 or head < 0:
		return
	var wanted := Vector2.ZERO
	if is_instance_valid(target) and target.visible and target.is_inside_tree():
		var at := skeleton.global_transform * skeleton.get_bone_global_pose(head).origin
		var point := target.global_position + Vector3.UP * eye_height
		var way := (skeleton.global_basis.orthonormalized().inverse() * (point - at))
		var yaw := atan2(way.x, way.z)
		if at.distance_to(point) < notice and absf(yaw) < BEHIND:
			var pitch := atan2(way.y, Vector2(way.x, way.z).length())
			wanted = Vector2(clampf(yaw, -YAW_LIMIT, YAW_LIMIT), clampf(pitch, -PITCH_LIMIT, PITCH_LIMIT))
	var share := 1.0 - exp(-EASE * delta)
	_yaw = lerpf(_yaw, wanted.x, share)
	_pitch = lerpf(_pitch, wanted.y, share)
	if absf(_yaw) + absf(_pitch) < 0.002:
		return
	_turn(skeleton, neck, 0.4)
	_turn(skeleton, head, 0.6)


func _turn(skeleton: Skeleton3D, bone: int, share: float) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.UP, _yaw * share) * Basis(Vector3.RIGHT, -_pitch * share) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
