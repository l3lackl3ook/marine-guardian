class_name PhotoPoseModifier
extends SkeletonModifier3D

## Khem's arms around the phone, as the sun, the front lens and other cameras
## see them. `influence` blends the pose in and out. An arm keeps its length: a
## phone held too far away is reached for, not stretched to.

## World-space places and directions, set every frame by the player.
var right_target := Vector3.ZERO
var left_target := Vector3.ZERO
var right_grip_dir := Vector3.FORWARD
var left_grip_dir := Vector3.FORWARD
var right_pole := Vector3.ZERO
var left_pole := Vector3.ZERO
## A selfie takes one hand.
var right_only := false


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	_hold(skeleton, "Right", right_target, right_grip_dir, right_pole)
	if not right_only:
		_hold(skeleton, "Left", left_target, left_grip_dir, left_pole)


func _hold(skeleton: Skeleton3D, side: String, target: Vector3, fingers: Vector3, elbow: Vector3) -> void:
	var hand := skeleton.find_bone(side + "Hand")
	var inside := skeleton.global_transform.affine_inverse()
	var wrist := LimbIK.reach(skeleton, skeleton.find_bone(side + "UpperArm"), skeleton.find_bone(side + "LowerArm"), hand, inside * target, inside * elbow)
	var turn := LimbIK.swing(LimbIK.finger_axis(skeleton, side), inside.basis * fingers)
	skeleton.set_bone_global_pose(hand, Transform3D(turn * skeleton.get_bone_global_rest(hand).basis, wrist))
