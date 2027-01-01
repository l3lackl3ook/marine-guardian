class_name RidePoseModifier
extends PhotoPoseModifier

## Astride the jet ski on top of the chair-sitting clip: chest over the bars,
## knees around the saddle, feet in the footwells, hands on the grips. The arms
## hang from the spine, so they are solved last.

## Degrees the chest tips forward. Skeletons face +Z in their own space.
@export var lean_deg: float = 7.0
## Radians the chest leans to his left, against or with the heel of the hull.
var sway := 0.0
## World-space places for the ankles. Left alone, the clip's legs show.
var right_foot := Vector3.INF
var left_foot := Vector3.INF
var right_knee := Vector3.INF
var left_knee := Vector3.INF


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var spine := skeleton.find_bone("Spine")
	var pose := skeleton.get_bone_global_pose(spine)
	pose.basis = Basis(Vector3.BACK, -sway) * Basis(Vector3.RIGHT, deg_to_rad(lean_deg)) * pose.basis
	skeleton.set_bone_global_pose(spine, pose)
	_leg(skeleton, "Right", right_foot, right_knee)
	_leg(skeleton, "Left", left_foot, left_knee)
	super()


func _leg(skeleton: Skeleton3D, side: String, foot: Vector3, knee: Vector3) -> void:
	if not foot.is_finite():
		return
	var into := skeleton.global_transform.affine_inverse()
	var ankle := skeleton.find_bone(side + "Foot")
	var at := LimbIK.reach(skeleton, skeleton.find_bone(side + "UpperLeg"), skeleton.find_bone(side + "LowerLeg"),
		ankle, into * foot, into * knee)
	skeleton.set_bone_global_pose(ankle, Transform3D(skeleton.get_bone_global_rest(ankle).basis, at))
