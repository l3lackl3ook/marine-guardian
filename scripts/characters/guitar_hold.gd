class_name GuitarHold
extends Node3D

## A guitar resting across a seated player's lap with both hands on it: the
## right one strums over the sound hole, the left one changes chords.

const MODEL := "res://assets/props/items/acoustic_guitar.glb"
## Guitar origin is the sound hole, neck along +Y, strings facing +Z.
const STRUM := Vector3(0.10, -0.02, 0.10)
const FRETS := [0.40, 0.46, 0.34, 0.43]
const BEAT := 0.52

var _hands := HandsOnModifier.new()
var _right := Marker3D.new()
var _left := Marker3D.new()
var _time := randf() * 10.0
var _fret := 0.40


## `body` is the node that faces -Z and `hips` the seated hip joint in its space.
static func give(body: Node3D, skeleton: Skeleton3D, hips: Vector3) -> GuitarHold:
	var hold := GuitarHold.new()
	body.add_child(hold)
	hold.position = hips + Vector3(0.05, 0.21, -0.27)
	hold.basis = Basis.from_euler(Vector3(deg_to_rad(-8.0), 0.0, 0.0)) * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, deg_to_rad(-72.0))
	if ResourceLoader.exists(MODEL):
		hold.add_child((load(MODEL) as PackedScene).instantiate())
	else:
		VenueUtils.guitar(hold).position = Vector3(0, -0.24, 0)
	hold.add_child(hold._right)
	hold.add_child(hold._left)
	hold._hands.body = body
	hold._hands.right_hold = hold._right
	hold._hands.left_hold = hold._left
	hold._hands.right_elbow = hips + Vector3(0.62, 0.12, 0.10)
	hold._hands.left_elbow = hips + Vector3(-0.55, -0.12, -0.05)
	skeleton.add_child(hold._hands)
	return hold


func set_playing(on: bool) -> void:
	visible = on
	_hands.influence = 1.0 if on else 0.0
	set_process(on)


func _exit_tree() -> void:
	if is_instance_valid(_hands):
		_hands.queue_free()


func _process(delta: float) -> void:
	_time += delta
	var beat := _time / BEAT
	var sweep := sin(beat * PI) * 0.045
	var chord: float = FRETS[int(beat / 8.0) % FRETS.size()]
	_fret = lerpf(_fret, chord, 1.0 - exp(-7.0 * delta))
	_aim(_right, STRUM + Vector3(sweep, 0.0, 0.0), Vector3(-0.9, 0.25, -0.15), Vector3(0.0, 0.0, -1.0))
	_aim(_left, Vector3(0.075, _fret, -0.045), Vector3(-0.75, 0.35, 0.45), Vector3(-0.55, 0.0, 0.8))


## Fingers and palm are given in guitar space.
func _aim(hold: Marker3D, at: Vector3, fingers: Vector3, palm: Vector3) -> void:
	hold.position = at
	var z := -fingers.normalized()
	var y := -(palm.slide(fingers.normalized())).normalized()
	hold.basis = Basis(y.cross(z), y, z)
