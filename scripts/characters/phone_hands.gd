class_name PhoneHands
extends Node3D

## What Khem sees of himself while he holds the phone. His hands are sculpted
## in the grip, so no pose can bend them out of shape, and only his own eyes
## see them. His body belongs to everybody else: other cameras, the front lens
## of the phone and the sun, which still draws his shadow.

const BODY := 1 << 18
const HANDS := 1 << 19
const EVERYTHING := (1 << 20) - 1
## Closer to his face than this, the body would be cut open by the lens.
const TOO_CLOSE := 0.62
## How far below the view the phone starts when it comes up.
const POCKET := Vector3(0.05, -0.34, 0.06)

var _pair := {}
var _worn := ""


static func hide_from_himself(model: Node) -> void:
	for mesh in model.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).layers = BODY


## What Khem's own camera may draw, given how near it is to his face.
static func eyes(distance: float) -> int:
	return EVERYTHING & ~BODY if distance < TOO_CLOSE else EVERYTHING & ~HANDS


## What the phone films: himself only through the front lens, his hands never.
static func lens(selfie: bool) -> int:
	return EVERYTHING & ~HANDS if selfie else EVERYTHING & ~HANDS & ~BODY


func wear(suit: bool) -> void:
	var wanted := "suit" if suit else "bare"
	if wanted == _worn:
		return
	_worn = wanted
	for child in get_children():
		child.queue_free()
	var made := (load("res://assets/characters/khem/hands_%s.glb" % wanted) as PackedScene).instantiate()
	add_child(made)
	for side in ["left", "right"]:
		var hand := made.find_child(side) as MeshInstance3D
		hand.layers = HANDS
		hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pair[side] = hand


## `press` is 0..1 while the right thumb taps the glass.
func hold(selfie: bool, press: float) -> void:
	_pair["left"].visible = not selfie
	_pair["right"].position = Vector3(-0.007, -0.004, -0.003) * press
