class_name PetPoseModifier
extends SkeletonModifier3D

## Khem kneels to pet or feed an animal: one knee down, the other foot flat,
## chest leaning in, right hand on the animal. The knees and the hand are solved
## against real places on the ground, so nothing sinks or stretches.

const HIPS := Vector3(0.0, 0.40, 0.12)
const LEFT_FOOT := Vector3(-0.13, 0.10, -0.34)
const LEFT_KNEE := Vector3(-0.16, 0.9, -0.9)
const RIGHT_FOOT := Vector3(0.12, 0.12, 0.27)
const RIGHT_KNEE := Vector3(0.14, 0.02, -0.9)
const LEAN := deg_to_rad(34.0)
const HEEL_UP := deg_to_rad(62.0)

## World-space goals, refreshed every frame by the player.
var hand_target := Vector3.ZERO
var hand_grip_dir := Vector3.FORWARD
var elbow_pole := Vector3.ZERO
## The node whose origin is on the floor and whose -Z is where Khem looks.
var stance: Node3D


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null or stance == null:
		return
	var from_stance := skeleton.global_transform.affine_inverse() * stance.global_transform
	_kneel(skeleton, from_stance)
	_reach(skeleton)


func _kneel(skeleton: Skeleton3D, from_stance: Transform3D) -> void:
	var hips := skeleton.find_bone("Hips")
	var hips_rest := skeleton.get_bone_global_rest(hips)
	skeleton.set_bone_global_pose(hips, Transform3D(hips_rest.basis, from_stance * HIPS))
	var spine := skeleton.find_bone("Spine")
	var spine_pose := skeleton.get_bone_global_pose(spine)
	var side_axis := (from_stance.basis * Vector3.RIGHT).normalized()
	spine_pose.basis = Basis(side_axis, -LEAN) * skeleton.get_bone_global_rest(spine).basis
	skeleton.set_bone_global_pose(spine, spine_pose)
	_leg(skeleton, from_stance, "Left", LEFT_FOOT, LEFT_KNEE, Basis())
	_leg(skeleton, from_stance, "Right", RIGHT_FOOT, RIGHT_KNEE, Basis(side_axis, -HEEL_UP))


func _leg(skeleton: Skeleton3D, from_stance: Transform3D, side: String, foot: Vector3, knee: Vector3, turn: Basis) -> void:
	var ankle := skeleton.find_bone(side + "Foot")
	var at := LimbIK.reach(skeleton, skeleton.find_bone(side + "UpperLeg"), skeleton.find_bone(side + "LowerLeg"),
		ankle, from_stance * foot, from_stance * knee)
	skeleton.set_bone_global_pose(ankle, Transform3D(turn * skeleton.get_bone_global_rest(ankle).basis, at))


func _reach(skeleton: Skeleton3D) -> void:
	var inverse := skeleton.global_transform.affine_inverse()
	var hand := skeleton.find_bone("RightHand")
	var at := LimbIK.reach(skeleton, skeleton.find_bone("RightUpperArm"), skeleton.find_bone("RightLowerArm"),
		hand, inverse * hand_target, inverse * elbow_pole, 0.055)
	var fingers := LimbIK.swing(LimbIK.finger_axis(skeleton, "Right"), inverse.basis * hand_grip_dir)
	skeleton.set_bone_global_pose(hand, Transform3D(fingers * skeleton.get_bone_global_rest(hand).basis, at))
