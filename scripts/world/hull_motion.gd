class_name HullMotion
extends RefCounted

## How a light hull answers throttle and rudder. It has to be pushed up to
## speed and runs on when the throttle closes, slides a little through a turn,
## heels into it, and comes off a pier with a bump instead of stopping dead.

const PUSH := 7.6
const BACK := 3.6
const DRAG := 0.22
const DRAG_FAST := 0.0275
const GRIP := 1.7
const RUDDER := 1.35
const ANSWER := 2.6
const HEEL_MOST := 0.40
const BOUNCE := 0.38

## Flat velocity through the water in metres per second.
var velocity := Vector3.ZERO
var yaw := 0.0
var spin := 0.0


func along() -> float:
	return velocity.dot(WalkMotion.heading(yaw))


## `throttle` and `rudder` run from -1 to 1, rudder positive to port.
func step(throttle: float, rudder: float, delta: float) -> Vector3:
	var ahead := WalkMotion.heading(yaw)
	var run := velocity.dot(ahead)
	var slide := velocity - ahead * run
	run += throttle * (PUSH if throttle > 0.0 else BACK) * delta
	run -= (DRAG * run + DRAG_FAST * run * absf(run)) * delta
	slide *= exp(-GRIP * delta)
	var bite := clampf(absf(run) / 3.5, 0.0, 1.0) * lerpf(1.0, 0.72, clampf((absf(run) - 7.0) / 7.0, 0.0, 1.0))
	bite = maxf(bite, absf(throttle) * 0.35)
	var wanted := rudder * RUDDER * bite * (1.0 if run > -0.4 else -1.0)
	spin = lerpf(spin, wanted, 1.0 - exp(-ANSWER * delta))
	yaw = wrapf(yaw + spin * delta, -PI, PI)
	velocity = WalkMotion.heading(yaw) * run + slide
	return velocity


## Pitch and roll the engine and the turn ask of the hull.
func trim(throttle: float) -> Vector2:
	var run := along()
	var climbing := maxf(throttle, 0.0) * smoothstep(0.5, 3.5, run) * (1.0 - 0.65 * smoothstep(6.0, 11.0, run))
	var heel := clampf(atan(run * spin / 9.8) * 0.85, -HEEL_MOST, HEEL_MOST)
	return Vector2(0.035 * smoothstep(5.0, 10.0, run) + 0.13 * climbing, heel)


## Runs into something with a face `normal` at `contact`, measured from the
## middle of the hull. Returns how hard it hit in metres per second.
func bump(normal: Vector3, contact: Vector3) -> float:
	var face := Vector3(normal.x, 0.0, normal.z)
	if face.length_squared() < 0.01:
		return 0.0
	face = face.normalized()
	var into := -velocity.dot(face)
	if into <= 0.0:
		return 0.0
	velocity += face * into * (1.0 + BOUNCE)
	velocity *= 0.92
	spin += clampf(contact.cross(face).y * into * 0.28, -1.2, 1.2)
	return into
