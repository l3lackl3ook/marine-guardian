class_name DiverPose
extends SkeletonModifier3D

## How a trained diver holds himself: flat in the water, hands folded under the
## chest, looking where he goes, and moving with slow frog kicks. The legs draw
## up, sweep out and together, then rest while he glides. In a hurry the fins
## flutter instead. The clip below only adds its breathing.

## Ankle places through a frog kick, in metres from the hip joint: sideways
## outward, up toward the head and forward toward the belly.
const FROG := [
	[0.00, Vector3(0.05, -0.80, -0.16)], [0.16, Vector3(0.12, -0.60, -0.34)], [0.28, Vector3(0.27, -0.46, -0.30)],
	[0.42, Vector3(0.44, -0.62, -0.20)], [0.55, Vector3(0.22, -0.80, -0.10)], [0.66, Vector3(0.05, -0.83, -0.08)],
	[1.00, Vector3(0.05, -0.80, -0.16)],
]
## How far the toes turn outward along with it, in radians.
const FLARE := [[0.0, 0.12], [0.18, 0.55], [0.30, 1.15], [0.46, 0.85], [0.62, 0.12], [1.0, 0.12]]
## How far the ankles bend from pointing along the leg.
const FLEX := [[0.0, 0.18], [0.18, 0.75], [0.30, 1.25], [0.46, 0.75], [0.62, 0.05], [1.0, 0.18]]
const LEG := 0.86

## 0..1 through a kick, 1 at rest.
var phase := 1.0
## 0 frog kicks, 1 flutter.
var effort := 0.0
## 1 upright with the head out of the water, treading.
var treading := 0.0
## How far the body lies over, which the neck bends back against.
var lying := 0.0
## -1..1, lets one hand and the hips lead a turn.
var turning := 0.0
## 0..1 full lungs widen the chest.
var breath := 0.5

var _time := 0.0
var _then := 0
var _metres := 0.0


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var now := Time.get_ticks_usec()
	_time += clampf((now - _then) * 0.000001, 0.0, 0.1) if _then > 0 else 0.0
	_then = now
	if _metres == 0.0:
		var hip := skeleton.get_bone_global_rest(skeleton.find_bone("LeftUpperLeg")).origin
		_metres = hip.distance_to(skeleton.get_bone_global_rest(skeleton.find_bone("LeftFoot")).origin) / LEG
	_spine(skeleton)
	for side in [-1.0, 1.0]:
		_leg(skeleton, side)
		_arm(skeleton, side)


func _spine(skeleton: Skeleton3D) -> void:
	_bend(skeleton, "Spine", 0.10 * lying, turning * 0.10)
	_bend(skeleton, "Chest", 0.08 * lying + 0.035 * (breath - 0.5), turning * 0.08)
	_bend(skeleton, "Neck", 0.46 * lying, turning * 0.16)
	_bend(skeleton, "Head", 0.40 * lying, turning * 0.20)


## Leans a bone backward and to his left. Skeletons face +Z.
func _bend(skeleton: Skeleton3D, bone: String, back: float, left: float) -> void:
	var index := skeleton.find_bone(bone)
	if index < 0:
		return
	var pose := skeleton.get_bone_global_pose(index)
	pose.basis = Basis(Vector3.BACK, -left) * Basis(Vector3.RIGHT, -back) * pose.basis
	skeleton.set_bone_global_pose(index, pose)


func _leg(skeleton: Skeleton3D, side: float) -> void:
	var name := "Left" if side > 0.0 else "Right"
	var upper := skeleton.find_bone(name + "UpperLeg")
	var foot := skeleton.find_bone(name + "Foot")
	var hip := skeleton.get_bone_global_pose(upper).origin
	var at := _along(FROG, phase) as Vector3
	var flare: float = _along(FLARE, phase)
	var flex: float = _along(FLEX, phase)
	at.z += sin(_time * 0.9 + side) * 0.012

	var beat := phase * TAU * 2.0 + (PI if side > 0.0 else 0.0)
	at = at.lerp(Vector3(0.05, -0.80 + absf(cos(beat)) * 0.02, -0.06 + sin(beat) * 0.27), effort)
	flare = lerpf(flare, 0.05, effort)
	flex = lerpf(flex, 0.12 + 0.30 * cos(beat), effort)

	var tread := _time * 2.6 + (PI if side > 0.0 else 0.0)
	at = at.lerp(Vector3(0.12 + 0.05 * cos(tread), -0.72 + 0.05 * sin(tread), 0.10 + 0.20 * sin(tread)), treading)
	flex = lerpf(flex, 0.45 + 0.25 * cos(tread), treading)

	var ankle := hip + Vector3(at.x * side, at.y, at.z) * _metres
	var knee := hip + Vector3((0.20 + flare * 0.32) * side, -0.35, 0.55 - 0.15 * flare) * _metres
	var rested := LimbIK.reach(skeleton, upper, skeleton.find_bone(name + "LowerLeg"), foot, ankle, knee)
	var rest := skeleton.get_bone_global_rest(foot).basis
	var shin := (rested - skeleton.get_bone_global_pose(skeleton.find_bone(name + "LowerLeg")).origin).normalized()
	var down := LimbIK.swing(Vector3.DOWN, shin)
	var point := Basis(Vector3.RIGHT, PI * 0.5 - 0.30 - flex) if flex < PI * 0.5 else Basis()
	skeleton.set_bone_global_pose(foot, Transform3D(down * Basis(Vector3.UP, flare * side) * point * rest, rested))


func _arm(skeleton: Skeleton3D, side: float) -> void:
	var name := "Left" if side > 0.0 else "Right"
	var upper := skeleton.find_bone(name + "UpperArm")
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var scull := sin(_time * 1.7 + side * 0.6) * 0.018
	var folded := Vector3(-0.13, -0.30 + scull, 0.27)
	var swept := Vector3(0.10, -0.52, -0.02)
	var wide := Vector3(0.30 + 0.10 * cos(_time * 2.4), -0.20, 0.26 + 0.12 * sin(_time * 2.4 + side))
	var at := folded.lerp(swept, effort * 0.9).lerp(wide, treading)
	at += Vector3(0.12, 0.06, 0.04) * maxf(turning * side, 0.0) * (1.0 - effort)
	var hand := shoulder + Vector3(at.x * side, at.y, at.z) * _metres
	var elbow := shoulder + Vector3((0.34 - 0.10 * effort) * side, -0.42, -0.10) * _metres
	var bone := skeleton.find_bone(name + "Hand")
	var wrist := LimbIK.reach(skeleton, upper, skeleton.find_bone(name + "LowerArm"), bone, hand, elbow)
	var fingers := Vector3(-0.75 * side, -0.15, 0.55).lerp(Vector3(0.0, -1.0, -0.1), effort).lerp(Vector3(0.55 * side, -0.25, 0.8), treading)
	var turn := LimbIK.swing(LimbIK.finger_axis(skeleton, name), fingers)
	skeleton.set_bone_global_pose(bone, Transform3D(turn * skeleton.get_bone_global_rest(bone).basis, wrist))


## Smooth value of a small table at `t`.
static func _along(table: Array, t: float) -> Variant:
	for i in range(1, table.size()):
		if t <= table[i][0]:
			var share := smoothstep(float(table[i - 1][0]), float(table[i][0]), t)
			return lerp(table[i - 1][1], table[i][1], share)
	return table.back()[1]
