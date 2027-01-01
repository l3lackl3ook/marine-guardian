class_name LimbIK

## Two-bone limb solver in skeleton space. Every solve swings the bones from
## their REST pose, so whatever clip plays underneath cannot leave a twist in an
## elbow, a knee or a wrist.


## Places the end of the limb as near `target` as its real length allows, bent
## toward `pole`, and returns where the end came to rest.
static func reach(skeleton: Skeleton3D, upper: int, lower: int, end: int, target: Vector3, pole: Vector3, slack := 0.03) -> Vector3:
	var rest_upper := skeleton.get_bone_global_rest(upper)
	var rest_lower := skeleton.get_bone_global_rest(lower)
	var rest_end := skeleton.get_bone_global_rest(end)
	var along_upper := rest_lower.origin - rest_upper.origin
	var along_lower := rest_end.origin - rest_lower.origin
	var a := along_upper.length()
	var b := along_lower.length()
	var root := skeleton.get_bone_global_pose(upper).origin
	var way := target - root
	if a < 0.001 or b < 0.001 or way.length_squared() < 0.000001:
		return target
	var direction := way.normalized()
	var distance := clampf(way.length(), absf(a - b) + 0.004, a + b - slack)
	var end_point := root + direction * distance
	var bend := (pole - root).slide(direction)
	if bend.length_squared() < 0.000001:
		bend = Vector3.DOWN.slide(direction)
	var cosine := clampf((a * a + distance * distance - b * b) / (2.0 * a * distance), -1.0, 1.0)
	var joint := root + direction * (cosine * a) + bend.normalized() * (sqrt(1.0 - cosine * cosine) * a)
	skeleton.set_bone_global_pose(upper, Transform3D(swing(along_upper, joint - root) * rest_upper.basis, root))
	skeleton.set_bone_global_pose(lower, Transform3D(swing(along_lower, end_point - joint) * rest_lower.basis, joint))
	return end_point


## Moves the end of a limb to `target` starting from the pose the clip gave it,
## so a foot that is already in place changes nothing. `ahead` tells which way a
## straight knee gives.
static func shift(skeleton: Skeleton3D, upper: int, lower: int, end: int, target: Vector3, ahead: Vector3, slack := 0.004) -> void:
	var hip := skeleton.get_bone_global_pose(upper)
	var knee := skeleton.get_bone_global_pose(lower)
	var ankle := skeleton.get_bone_global_pose(end)
	var a := hip.origin.distance_to(knee.origin)
	var b := knee.origin.distance_to(ankle.origin)
	var way := target - hip.origin
	if a < 0.001 or b < 0.001 or way.length_squared() < 0.000001:
		return
	var distance := clampf(way.length(), absf(a - b) + 0.004, a + b - slack)
	var end_point := hip.origin + way.normalized() * distance
	var direction := way.normalized()
	var bend := (knee.origin - hip.origin).slide((ankle.origin - hip.origin).normalized())
	var toward := (bend.normalized() * minf(bend.length() * 40.0, 1.0) + ahead.normalized() * 0.15).slide(direction)
	if toward.length_squared() < 0.000001:
		return
	var cosine := clampf((a * a + distance * distance - b * b) / (2.0 * a * distance), -1.0, 1.0)
	var joint := hip.origin + direction * (cosine * a) + toward.normalized() * (sqrt(1.0 - cosine * cosine) * a)
	var turned := swing(knee.origin - hip.origin, joint - hip.origin)
	skeleton.set_bone_global_pose(upper, Transform3D(turned * hip.basis, hip.origin))
	var shin := swing(turned * (ankle.origin - knee.origin), end_point - joint) * turned
	skeleton.set_bone_global_pose(lower, Transform3D(shin * knee.basis, joint))
	skeleton.set_bone_global_pose(end, Transform3D(ankle.basis, end_point))


static func swing(from: Vector3, to: Vector3) -> Basis:
	if from.length_squared() < 0.000001 or to.length_squared() < 0.000001:
		return Basis()
	return Basis(Quaternion(from.normalized(), to.normalized()))


## The direction the fingers point at rest. The middle finger is preferred so
## both hands of every rig agree, whatever order its bones are listed in.
static func finger_axis(skeleton: Skeleton3D, side: String) -> Vector3:
	var hand := skeleton.find_bone(side + "Hand")
	for finger in ["MiddleProximal", "IndexProximal"]:
		var bone := skeleton.find_bone(side + finger)
		if bone >= 0:
			return skeleton.get_bone_global_rest(bone).origin - skeleton.get_bone_global_rest(hand).origin
	var elbow := skeleton.find_bone(side + "LowerArm")
	return skeleton.get_bone_global_rest(hand).origin - skeleton.get_bone_global_rest(elbow).origin
