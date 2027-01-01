class_name SitModifier
extends SkeletonModifier3D

## Brings the hips of a sitting clip down or up to the seat that is really
## there, and leaves both feet where the clip planted them.

## Metres between the clip's own seat height and the real one.
var lift := 0.0


func _process_modification_with_delta(_delta: float) -> void:
	if absf(lift) < 0.004:
		return
	var skeleton := get_skeleton()
	var scale_up := 1.0 / maxf(skeleton.global_basis.get_scale().y, 0.0001)
	var feet := {}
	var knees := {}
	for side in ["Left", "Right"]:
		feet[side] = skeleton.get_bone_global_pose(skeleton.find_bone(side + "Foot"))
		knees[side] = skeleton.get_bone_global_pose(skeleton.find_bone(side + "LowerLeg")).origin
	var hips := skeleton.find_bone("Hips")
	var pose := skeleton.get_bone_global_pose(hips)
	pose.origin.y += lift * scale_up
	skeleton.set_bone_global_pose(hips, pose)
	for side in ["Left", "Right"]:
		var foot := skeleton.find_bone(side + "Foot")
		var planted: Transform3D = feet[side]
		var pole: Vector3 = knees[side] + Vector3(0.0, 0.3, 0.6) * scale_up
		planted.origin = LimbIK.reach(skeleton, skeleton.find_bone(side + "UpperLeg"),
			skeleton.find_bone(side + "LowerLeg"), foot, planted.origin, pole, 0.02)
		skeleton.set_bone_global_pose(foot, planted)
