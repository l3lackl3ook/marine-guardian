class_name WalkMotion
extends RefCounted

## How a person's weight moves over ground. Speed builds up and runs out, the
## way he faces is the way he goes, a turn leans him inward, and letting go of
## the stick ends on a planted foot instead of freezing in mid-stride.

const BUILD := 11.0
const BRAKE := 9.0
## Radians per second, from standing to full speed.
const TURN_STANDING := 13.0
const TURN_RUNNING := 5.2
const FAST := 5.2
const LEAN_MOST := 0.19
const PITCH_MOST := 0.10
const LEANS := 7.5
## The slowest creep of the step that ends a walk.
const LAST_STEP := 0.55
const GRAVITY := 9.8

## Yaw he faces. Forward is -Z.
var facing := 0.0
var speed := 0.0
## Tilt of the whole body about his feet: x backward, z to his left.
var lean := Vector3.ZERO

var _spun := 0.0


static func heading(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## `wish` is a flat direction or zero, `top` the speed the ground allows, and
## `planted` tells whether both feet are down. Returns the velocity to walk with.
func step(wish: Vector3, top: float, planted: bool, delta: float) -> Vector3:
	var before := speed
	var pace := clampf(speed / FAST, 0.0, 1.0)
	_spun = 0.0
	if wish.length_squared() > 0.0001:
		var off := wrapf(atan2(-wish.x, -wish.z) - facing, -PI, PI)
		var most := lerpf(TURN_STANDING, TURN_RUNNING, pace) * delta
		var turn := clampf(off * minf(1.0, 14.0 * delta), -most, most)
		if absf(off) > 0.6:
			turn = signf(off) * minf(most, absf(off))
		facing = wrapf(facing + turn, -PI, PI)
		_spun = turn / maxf(delta, 0.0001)
		var room := clampf(cos(off) * 1.15, 0.12, 1.0)
		var wanted := top * room
		speed = move_toward(speed, wanted, (BUILD if wanted > speed else BRAKE) * delta)
	elif speed > 0.0:
		speed = maxf(speed - BRAKE * delta, 0.0)
		if speed < LAST_STEP and not planted and before > 0.0:
			speed = minf(before, LAST_STEP)
	lean = lean.lerp(tilt(speed, _spun, (speed - before) / maxf(delta, 0.0001)), 1.0 - exp(-LEANS * delta))
	return heading(facing) * speed


## How a body holds itself against a turn of `spun` radians per second and a
## push of so many metres per second squared.
static func tilt(pace: float, spun: float, push: float) -> Vector3:
	var side := clampf(atan(pace * spun / GRAVITY * 0.42), -LEAN_MOST, LEAN_MOST)
	return Vector3(clampf(-push / GRAVITY * 0.10, -PITCH_MOST, PITCH_MOST), 0.0, side)


## Takes over from another mover, such as a swim or a jump.
func start(yaw: float, velocity: Vector3) -> void:
	facing = yaw
	speed = maxf(Vector2(velocity.x, velocity.z).dot(Vector2(-sin(yaw), -cos(yaw))), 0.0)
	lean = Vector3.ZERO


## Runs into something: only as fast as he really got.
func blocked(real: Vector3) -> void:
	speed = minf(speed, maxf(Vector2(real.x, real.z).length(), 0.0))
