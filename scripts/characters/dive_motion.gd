class_name DiveMotion
extends RefCounted

## A diver's weight in the water. Fins push only while they sweep, then the body
## glides and the water takes the speed back. Full lungs lift him, empty lungs
## let him sink, and the sea carries him along.

## Kicks per second, and the push of one sweep in metres per second squared.
const CALM_KICK := 0.80
const CALM_PUSH := 8.6
const HARD_KICK := 1.45
const HARD_PUSH := 24.0
## Share of a kick in which the legs draw up, and in which they push.
const DRAWN := 0.28
const SWEPT := 0.62

## Water resistance along the body and across it. Without a kick to come he
## spreads his arms and fins, which stops him sooner.
const SLIP := 0.24
const SLIP_SLOW := 0.16
const SPREAD := 0.60
const BROADSIDE := 2.6
const VERTICAL := 1.05
const TURN := 3.4

const SCULL := 1.5

const LIFT := 1.9
const INHALE := 1.7
const EXHALE := 2.5
const FIN_LIFT := 2.0

## Metres per second through the world.
var velocity := Vector3.ZERO
## Direction the body points along, in the world.
var heading := Vector3.FORWARD
## 0..1 through one kick. It rests at 1, legs together.
var phase := 1.0
## 0 empty, 1 full lungs.
var breath := 0.55
## Whether he is breathing out right now.
var exhaling := false
var effort := 0.0

var _held := 0.0


## `wish` is the direction he wants to swim in, `rise` -1..1 is breath held in or
## let out by the player, `water` how fast the sea moves here.
func step(wish: Vector3, hard: bool, rise: float, water: Vector3, delta: float) -> Vector3:
	var through := velocity - water
	var swimming := wish.length() > 0.05
	effort = move_toward(effort, (1.0 if hard else 0.0) if swimming else 0.0, 2.2 * delta)
	_breathe(rise, delta)
	if swimming:
		var way := wish.normalized()
		heading = _turned(heading, way, TURN * (1.0 + 0.5 * effort) * delta)
	_kick(swimming, delta)

	var along := through.dot(heading)
	var across := through - heading * along
	along += _push() * delta
	along -= (SLIP * along * absf(along) + (SLIP_SLOW if swimming else SPREAD) * along) * delta
	across.x *= exp(-BROADSIDE * delta)
	across.z *= exp(-BROADSIDE * delta)
	across.y *= exp(-VERTICAL * delta)
	through = heading * along + across

	_held = move_toward(_held, absf(rise), 1.6 * delta) if rise != 0.0 else 0.0
	through.y += (breath - 0.5) * 2.0 * LIFT * delta
	through.y += rise * _held * FIN_LIFT * delta * (1.0 - clampf(absf(through.y) / 2.6, 0.0, 1.0))
	velocity = through + water
	return velocity


## Rides the waves with his head out. `above` is how far he is over the line he
## floats at.
func ride(above: float, delta: float) -> Vector3:
	velocity.y = lerpf(velocity.y, clampf(-above * 5.0, -2.5, 2.5), 1.0 - exp(-9.0 * delta))
	return velocity


## Holding a camera: small strokes of the fins push him any way without turning
## him, and he keeps his breath low so that the picture stays still.
func scull(wish: Vector3, look: Vector3, rise: float, water: Vector3, delta: float) -> Vector3:
	effort = move_toward(effort, 0.0, 2.2 * delta)
	_breathe(rise, delta)
	heading = _turned(heading, look, TURN * 2.0 * delta)
	_kick(wish.length() > 0.05, delta)
	var wanted := water + wish * SCULL + Vector3.UP * (rise * SCULL * 0.8 + (breath - 0.5) * 0.12)
	velocity = velocity.lerp(wanted, 1.0 - exp(-2.6 * delta))
	return velocity


## Speed through the water, which is what fins and clips care about.
func pace(water: Vector3) -> float:
	return (velocity - water).length()


## 0 at rest, 1 in the middle of the sweep.
func sweep() -> float:
	return sin(PI * clampf((phase - DRAWN) / (SWEPT - DRAWN), 0.0, 1.0))


func start(entering: Vector3, facing: float) -> void:
	velocity = entering
	heading = WalkMotion.heading(facing)
	phase = 1.0
	breath = 0.9


func _breathe(rise: float, delta: float) -> void:
	if rise > 0.0:
		breath = move_toward(breath, 1.0, delta / 0.9)
		exhaling = false
	elif rise < 0.0:
		breath = move_toward(breath, 0.0, delta / 0.9)
		exhaling = breath > 0.02
	elif exhaling:
		breath -= delta / EXHALE
		exhaling = breath > 0.32
	else:
		breath += delta / INHALE * 0.7
		exhaling = breath > 0.68


func _kick(swimming: bool, delta: float) -> void:
	if phase >= 1.0 and swimming:
		phase = 0.0
	if phase < 1.0:
		var rate := lerpf(CALM_KICK, HARD_KICK, effort)
		phase = minf(phase + rate * delta, 1.0)


func _push() -> float:
	return sweep() * lerpf(CALM_PUSH, HARD_PUSH, effort)


static func _turned(from: Vector3, to: Vector3, most: float) -> Vector3:
	var angle := from.angle_to(to)
	if angle < 0.001:
		return to
	var axis := from.cross(to)
	if axis.length_squared() < 0.000001:
		axis = Vector3.UP
	return from.rotated(axis.normalized(), minf(angle, most)).normalized()
