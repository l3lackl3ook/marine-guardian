class_name RollingChair
extends Node3D

## An office chair on castors. Whoever sits on it is carried along, so nobody
## has to climb out through the desk.

const MODEL := "res://assets/props/furniture/office_chair.glb"
const PULL := 0.62
const TIME := 0.6

var top := 0.5
var _tucked: Vector3


## The chair looks along its own -Z, the way its sitter does.
static func place(parent: Node3D, at: Vector3, yaw_deg: float) -> RollingChair:
	var chair := RollingChair.new()
	parent.add_child(chair)
	chair.position = at
	chair.rotation_degrees.y = yaw_deg
	chair._tucked = at
	var model := (load(MODEL) as PackedScene).instantiate() as Node3D
	chair.add_child(model)
	ModelUtils.scale_to_height(model, 1.0)
	ModelUtils.ground_model(model, at.y)
	ModelUtils.center_model_xz(model)
	chair.top = ModelUtils.seat_height(model)
	var body := AnimatableBody3D.new()
	body.collision_layer = GroundNav.PEOPLE_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.95, 0.5)
	shape.shape = box
	shape.position.y = 0.48
	body.add_child(shape)
	chair.add_child(body)
	return chair


func roll(out: bool) -> void:
	var goal := _tucked + (basis.z * PULL if out else Vector3.ZERO)
	var tween := create_tween()
	tween.tween_property(self, "position", goal, TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
