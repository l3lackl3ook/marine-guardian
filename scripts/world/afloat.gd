class_name Afloat
extends RefCounted

## The weight of a hull on the real waves. The sea lifts it at bow, stern and
## both sides, so a crest that passes below raises the bow first, and a heavy
## hull answers later than a light one.

var heave := 0.0
## Radians, bow up and starboard side up.
var pitch := 0.0
var roll := 0.0

var _reach: Vector2
var _spring: float
var _calm: float
var _heaving := 0.0
var _pitching := 0.0
var _rolling := 0.0


## `length` and `beam` of the waterline in metres, `heavy` 1 for a jet ski up to
## 4 for a wreck barge.
func _init(length: float, beam: float, heavy := 1.0) -> void:
	_reach = Vector2(beam, length) * 0.42
	_spring = 26.0 / heavy
	_calm = 5.4 / sqrt(heavy)


## Sets the hull on the water as it lies there, without a first jolt.
func settle(at: Vector3, yaw: float) -> void:
	var sea := _sea_under(at, yaw)
	heave = sea.x
	pitch = sea.y
	roll = sea.z
	_heaving = 0.0
	_pitching = 0.0
	_rolling = 0.0


## `trim` is the pitch and roll its own engine and rudder ask for.
func ride(at: Vector3, yaw: float, delta: float, trim := Vector2.ZERO) -> void:
	var sea := _sea_under(at, yaw)
	_heaving += ((sea.x - heave) * _spring - _heaving * _calm) * delta
	_pitching += ((sea.y + trim.x - pitch) * _spring - _pitching * _calm) * delta
	_rolling += ((sea.z + trim.y - roll) * _spring * 0.8 - _rolling * _calm * 0.8) * delta
	heave += _heaving * delta
	pitch += _pitching * delta
	roll += _rolling * delta


## A knock from the side, a wave or somebody stepping aboard.
func knock(down: float, tip: float, heel: float) -> void:
	_heaving -= down
	_pitching += tip
	_rolling += heel


func pose(yaw: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)


func _sea_under(at: Vector3, yaw: float) -> Vector3:
	var ahead := Vector2(-sin(yaw), -cos(yaw)) * _reach.y
	var side := Vector2(cos(yaw), -sin(yaw)) * _reach.x
	var bow := Sea.height(at.x + ahead.x, at.z + ahead.y)
	var stern := Sea.height(at.x - ahead.x, at.z - ahead.y)
	var starboard := Sea.height(at.x + side.x, at.z + side.y)
	var port := Sea.height(at.x - side.x, at.z - side.y)
	return Vector3((bow + stern + starboard + port) * 0.25, atan2(bow - stern, _reach.y * 2.0), atan2(starboard - port, _reach.x * 2.0))
