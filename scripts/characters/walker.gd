class_name Walker
extends RefCounted

## Walks a person along a route. The body turns before it strides, travels only
## the way it faces, and eases in and out, and the rig is told the true ground
## speed, so planted feet stay planted.

const TURN := 6.0
const BRAKING := 5.0
const ARRIVE := 0.12
const CORNER := 0.5
const SETTLE := 1.2
const PERSONAL_SPACE := 0.95

var speed := 0.0
var acceleration := 3.0
## Somebody to wait for instead of walking through.
var give_way_to: Node3D

var _body: Node3D
var _rig: ActorRig
var _route := PackedVector3Array()
var _stuck := 0.0


func _init(body: Node3D, rig: ActorRig) -> void:
	_body = body
	_rig = rig


func go(target: Vector3) -> bool:
	_route = GroundNav.route(_body.global_position, target)
	_stuck = 0.0
	return not _route.is_empty()


## Walks through given points, for places the survey does not cover.
func follow(points: Array) -> void:
	_route = PackedVector3Array(points)
	_stuck = 0.0


func halt() -> void:
	_route.clear()


func is_walking() -> bool:
	return not _route.is_empty() or speed > RigMotion.STILL


## Moves one frame. Returns true once the person stands at the end of the route.
func step(delta: float, top_speed: float) -> bool:
	var wanted := 0.0
	var before := speed
	var turned := _body.global_rotation.y
	if not _route.is_empty():
		var way := _route[0] - _body.global_position
		way.y = 0.0
		var last := _route.size() == 1
		if way.length() < (ARRIVE if last else CORNER) or (last and _stuck > SETTLE and way.length() < 0.6):
			_route.remove_at(0)
			_stuck = 0.0
		else:
			wanted = top_speed * _steer(way, delta)
			if last:
				wanted = minf(wanted, maxf(0.3, way.length() * 1.8))
			if _is_ahead(way):
				wanted = 0.0
			_stuck = _stuck + delta if last and way.length() < 0.6 else 0.0
	speed = move_toward(speed, wanted, (acceleration if wanted > speed else maxf(BRAKING, acceleration)) * delta)
	var forward := -_body.global_basis.z
	forward.y = 0.0
	_body.global_position += forward.normalized() * speed * delta
	_body.global_position.y = lerpf(_body.global_position.y, GroundNav.height_at(_body.global_position), 1.0 - exp(-10.0 * delta))
	_rig.move(speed)
	_rig.lean(speed, angle_difference(turned, _body.global_rotation.y) / delta, (speed - before) / delta, delta)
	return _route.is_empty() and speed < RigMotion.STILL


func _is_ahead(way: Vector3) -> bool:
	if not is_instance_valid(give_way_to):
		return false
	var gap := give_way_to.global_position - _body.global_position
	gap.y = 0.0
	return gap.length() < PERSONAL_SPACE and gap.normalized().dot(way.normalized()) > 0.35


## Turns toward `way` and returns how much of the top speed the turn allows.
func _steer(way: Vector3, delta: float) -> float:
	turn_to(atan2(-way.x, -way.z), delta)
	var off := absf(angle_difference(_body.global_rotation.y, atan2(-way.x, -way.z)))
	return clampf(1.25 - off, 0.0, 1.0)


func turn_to(yaw: float, delta: float) -> void:
	_body.global_rotation.y = lerp_angle(_body.global_rotation.y, yaw, 1.0 - exp(-TURN * delta))


func turn_toward(point: Vector3, delta: float) -> void:
	var way := point - _body.global_position
	if Vector2(way.x, way.z).length() > 0.1:
		turn_to(atan2(-way.x, -way.z), delta)
