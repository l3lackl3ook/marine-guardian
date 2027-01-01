class_name HandsOnModifier
extends SkeletonModifier3D

## Puts both hands on something real: a guitar, a fishing rod, a tray. A hold is
## a node at the wrist whose -Z is where the fingers point and whose -Y is where
## the palm looks.

var right_hold: Node3D
var left_hold: Node3D
## Where each elbow is drawn to, in the space of `body`.
var body: Node3D
var right_elbow := Vector3(0.6, 0.75, 0.35)
var left_elbow := Vector3(-0.6, 0.75, 0.25)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if body == null:
		return
	_hold(skeleton, "Right", right_hold, right_elbow)
	_hold(skeleton, "Left", left_hold, left_elbow)


func _hold(skeleton: Skeleton3D, side: String, hold: Node3D, elbow: Vector3) -> void:
	if not is_instance_valid(hold):
		return
	var into := skeleton.global_transform.affine_inverse()
	var hand := skeleton.find_bone(side + "Hand")
	var at := LimbIK.reach(skeleton, skeleton.find_bone(side + "UpperArm"), skeleton.find_bone(side + "LowerArm"),
		hand, into * hold.global_position, into * (body.global_transform * elbow))
	var grip := (into.basis * hold.global_basis).orthonormalized()
	var rest := _frame(LimbIK.finger_axis(skeleton, side), Vector3.DOWN)
	var goal := _frame(-grip.z, -grip.y)
	var turn := goal * rest.inverse()
	skeleton.set_bone_global_pose(hand, Transform3D(turn * skeleton.get_bone_global_rest(hand).basis, at))


static func _frame(fingers: Vector3, palm: Vector3) -> Basis:
	var x := fingers.normalized()
	var y := palm.slide(x).normalized()
	return Basis(x, y, x.cross(y))
