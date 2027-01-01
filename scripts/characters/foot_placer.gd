class_name FootPlacer
extends SkeletonModifier3D

## Puts feet on the surface that is really there: a stair, a plank, a slope of
## sand. The clip still decides where a foot goes and when it lifts. This raises
## or lowers it to the ground below it, tilts the sole with the slope, lets the
## hips down so that the lower foot reaches, and tells when a foot lands.

signal stepped(left: bool, at: Vector3, normal: Vector3, on: Object)

const LOOK_UP := 0.55
const LOOK_DOWN := 0.60
const FOLLOW := 16.0
## Heights of a sole above the ground at which it counts as lifted and as down.
const LIFTED := 0.050
const DOWN := 0.022
const TILT_MOST := 0.62
## How far a clip may be off its own floor before that counts as a jump.
const DRIFT_UP := 0.10
const DRIFT_DOWN := -0.04
## Beyond this nobody can see a sole.
const SIGHT := 26.0
const SIDES := ["Left", "Right"]

## The node whose origin is on the ground between the feet and whose -Z is ahead.
var body: Node3D
## Bodies that carry feet.
var mask := 1
## Off while riding, sitting, swimming or in the air.
var standing := true

var _legs: Array[Dictionary] = []
var _drop := 0.0
var _level := 0.0
var _weight := 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var _then := 0


static func on(skeleton: Skeleton3D, whose: Node3D) -> FootPlacer:
	var made := FootPlacer.new()
	made.name = "FootPlacer"
	made.body = whose
	skeleton.add_child(made)
	return made


## Metres the hips went down so that both feet reach.
func hips_drop() -> float:
	return _drop


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null or body == null or not body.is_inside_tree():
		return
	if _legs.is_empty():
		_measure(skeleton)
	var now := Time.get_ticks_usec()
	var delta := clampf((now - _then) * 0.000001, 0.0, 0.1) if _then > 0 else 0.0
	_then = now
	var camera := body.get_viewport().get_camera_3d()
	var seen := camera != null and camera.global_position.distance_squared_to(body.global_position) < SIGHT * SIGHT
	_weight = move_toward(_weight, 1.0 if standing and seen else 0.0, 6.0 * delta)
	if _weight <= 0.0:
		return

	var space := body.get_world_3d().direct_space_state
	var out := skeleton.global_transform
	var into := out.affine_inverse()
	var base := body.global_position.y
	var follow := 1.0 - exp(-FOLLOW * delta) if delta > 0.0 else 1.0
	var lowest := INF
	var hanging := INF
	for leg in _legs:
		var ankle: Vector3 = out * skeleton.get_bone_global_pose(leg["foot"]).origin
		var toe: Vector3 = out * skeleton.get_bone_global_pose(leg["toes"]).origin
		var under := _ground(space, ankle.lerp(toe, 0.35), base)
		var step: float = clampf(under["y"] - base, -LOOK_DOWN, LOOK_UP)
		leg["rise"] = lerpf(leg["rise"], step, follow)
		leg["normal"] = (leg["normal"] as Vector3).lerp(under["normal"], follow).normalized()
		leg["ankle"] = ankle
		lowest = minf(lowest, leg["rise"])
		leg["clear"] = minf(ankle.y - float(leg["ankle_high"]), toe.y - float(leg["toe_high"])) - base
		hanging = minf(hanging, leg["clear"])
		_notice_step(leg, float(leg["clear"]) + _level, under)
	var level := clampf(-hanging, DRIFT_DOWN, DRIFT_UP)
	_level = lerpf(_level, level, 1.0 - exp(-(24.0 if level > _level else 3.0) * delta)) if delta > 0.0 else level
	_drop = lerpf(_drop, clampf(lowest, -LOOK_DOWN, 0.12), follow)

	var up := into.basis * Vector3.UP
	var hips := skeleton.find_bone("Hips")
	var pelvis := skeleton.get_bone_global_pose(hips)
	pelvis.origin += up * (_drop + _level) * _weight
	skeleton.set_bone_global_pose(hips, pelvis)
	var ahead := into.basis * -body.global_basis.z
	for leg in _legs:
		var target: Vector3 = leg["ankle"] + Vector3.UP * (float(leg["rise"]) + _level) * _weight
		LimbIK.shift(skeleton, leg["upper"], leg["lower"], leg["foot"], into * target, ahead)
		_tilt(skeleton, leg, into)


## At rest the soles stand on the floor of `body`, which tells how high ankles
## and toe joints sit above a sole.
func _measure(skeleton: Skeleton3D) -> void:
	var upright := body.global_transform.affine_inverse() * skeleton.global_transform
	for side: String in SIDES:
		var foot := skeleton.find_bone(side + "Foot")
		var toes := skeleton.find_bone(side + "Toes")
		_legs.append({
			"left": side == "Left",
			"upper": skeleton.find_bone(side + "UpperLeg"), "lower": skeleton.find_bone(side + "LowerLeg"),
			"foot": foot, "toes": toes,
			"ankle_high": (upright * skeleton.get_bone_global_rest(foot).origin).y,
			"toe_high": (upright * skeleton.get_bone_global_rest(toes).origin).y,
			"rise": 0.0, "clear": 0.0, "normal": Vector3.UP, "ankle": Vector3.ZERO, "up": false,
		})


func _ground(space: PhysicsDirectSpaceState3D, at: Vector3, base: float) -> Dictionary:
	_ray.collision_mask = mask
	_ray.from = Vector3(at.x, base + LOOK_UP, at.z)
	_ray.to = Vector3(at.x, base - LOOK_DOWN, at.z)
	if body is CollisionObject3D:
		_ray.exclude = [(body as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(_ray)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.55:
		return {"y": base, "normal": Vector3.UP, "body": null}
	return {"y": hit["position"].y, "normal": hit["normal"], "body": hit["collider"]}


## A sole lies along the slope while it carries weight and hangs free in the air.
func _tilt(skeleton: Skeleton3D, leg: Dictionary, into: Transform3D) -> void:
	var carries := 1.0 - clampf((float(leg["clear"]) + _level - 0.02) / 0.12, 0.0, 1.0)
	var turn := LimbIK.swing(into.basis * Vector3.UP, into.basis * (leg["normal"] as Vector3))
	var angle := turn.get_rotation_quaternion().get_angle()
	if angle < 0.004 or carries <= 0.0:
		return
	var share := carries * _weight * minf(TILT_MOST / angle, 1.0)
	var pose := skeleton.get_bone_global_pose(leg["foot"])
	pose.basis = Basis(Quaternion().slerp(turn.get_rotation_quaternion(), share)) * pose.basis
	skeleton.set_bone_global_pose(leg["foot"], pose)


func _notice_step(leg: Dictionary, clearance: float, under: Dictionary) -> void:
	if leg["up"] and clearance < DOWN:
		leg["up"] = false
		var at: Vector3 = leg["ankle"]
		stepped.emit(leg["left"], Vector3(at.x, under["y"], at.z), under["normal"], under["body"])
	elif clearance > LIFTED:
		leg["up"] = true
