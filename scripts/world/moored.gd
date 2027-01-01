class_name Moored
extends AnimatableBody3D

## Anything tied up on the water: a boat at its berth, a pontoon, a buoy. It
## rides the real waves, tugs at its line with the current, gives way when a
## hull runs into it, and dips where somebody stands on it.

const PULL := 1.5
const CALM := 0.9
const TUG := 0.55
const SWING_BACK := 1.2
## Metres per second a knock of one metre per second leaves it with.
const GIVE := 0.55
const SIGHT := 90.0

var _home: Vector3
var _yaw := 0.0
var _slack := 0.4
var _heavy := 1.0
var _hull: Afloat
var _drift := Vector3.ZERO
var _drifting := Vector3.ZERO
var _swing := 0.0
var _swinging := 0.0
var _half: Vector2


## `at` is where its origin lies on calm water. `slack` is how far the line lets
## it go, `heavy` runs from 1 for a jet ski to 4 for a barge.
static func tie(world: Node3D, label: String, at: Vector3, yaw: float, length: float, beam: float, heavy: float, slack := 0.4) -> Moored:
	var made := Moored.new()
	made.name = label
	made.sync_to_physics = false
	made.collision_layer = 1
	made.collision_mask = 0
	made._home = at
	made._yaw = yaw
	made._slack = slack
	made._heavy = heavy
	made._half = Vector2(beam, length) * 0.5
	made._hull = Afloat.new(length, beam, heavy)
	made.position = at
	made.rotation.y = yaw
	world.add_child(made)
	made._hull.settle(at, yaw)
	return made


func add_box(center: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = center
	add_child(shape)


## A hull ran into it at `hard` metres per second.
func nudged(way: Vector3, hard: float) -> void:
	_drifting += Vector3(way.x, 0.0, way.z) * hard * GIVE / _heavy
	_swinging += way.cross(global_basis.z).y * hard * 0.10 / _heavy
	_hull.knock(0.0, 0.0, way.dot(global_basis.x) * hard * 0.12 / _heavy)


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(_home) > SIGHT * SIGHT:
		return
	_drifting += (Sea.current(_home) * TUG - _drift * PULL - _drifting * CALM) * delta
	_drift = (_drift + _drifting * delta).limit_length(_slack)
	_drift.y = 0.0
	_swinging += (-_swing * SWING_BACK - _swinging * CALM) * delta
	_swing = clampf(_swing + _swinging * delta, -0.16, 0.16)
	var at := _home + _drift
	_hull.ride(at, _yaw + _swing, delta, _weight_aboard())
	global_transform = Transform3D(_hull.pose(_yaw + _swing), at + Vector3.UP * _hull.heave)


## Whoever stands on it presses that end and that side down.
func _weight_aboard() -> Vector2:
	var visitor := GameManager.active_avatar as Node3D
	if visitor == null:
		return Vector2.ZERO
	var on := global_transform.affine_inverse() * visitor.global_position
	if absf(on.x) > _half.x or absf(on.z) > _half.y or on.y < -0.2 or on.y > 1.2:
		return Vector2.ZERO
	return Vector2(on.z / _half.y * 0.022, -on.x / _half.x * 0.075) / _heavy
