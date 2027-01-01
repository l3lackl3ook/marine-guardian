class_name DiveKit
extends Node3D

## Tank, mask and fins for a buddy who owns no dive suit model. Worn on the
## bones and shown only in the water.

const TANK := "res://assets/props/items/oxygen_tank.glb"
const MASK := "res://assets/props/gear/dive_mask.glb"
const FIN := "res://assets/props/gear/dive_fin.glb"

var _worn: Array[Node3D] = []


static func wear(rig: ActorRig) -> DiveKit:
	var kit := DiveKit.new()
	rig.add_child(kit)
	kit._strap(rig, TANK, "UpperChest", Vector3(0.0, 0.02, -0.17), Vector3(0, 0, 0), 0.62)
	kit._strap(rig, MASK, "Head", Vector3(0.0, 0.10, 0.10), Vector3.ZERO, 0.0)
	kit._strap(rig, FIN, "LeftToes", Vector3.ZERO, Vector3.ZERO, 0.0)
	kit._strap(rig, FIN, "RightToes", Vector3.ZERO, Vector3.ZERO, 0.0)
	kit.show_kit(false)
	return kit


## `offset` is in metres in the upright, +Z-facing space of the skeleton.
func _strap(rig: ActorRig, path: String, bone: String, offset: Vector3, turn_deg: Vector3, height: float) -> void:
	var index := rig.skeleton.find_bone(bone)
	if index < 0 or not ResourceLoader.exists(path):
		return
	var socket := BoneAttachment3D.new()
	socket.bone_name = bone
	rig.skeleton.add_child(socket)
	var item := (load(path) as PackedScene).instantiate() as Node3D
	var rest := rig.skeleton.get_bone_global_rest(index)
	var metres := 1.0 / maxf(rig.skeleton.global_basis.get_scale().y, 0.0001)
	add_child(item)
	var size := height / maxf(ModelUtils.measure_height(item), 0.001) if height > 0.0 else 1.0
	var upright := Transform3D(Basis.from_euler(turn_deg * PI / 180.0).scaled(Vector3.ONE * size * metres), offset * metres)
	item.reparent(socket, false)
	item.transform = Transform3D(rest.basis.inverse(), Vector3.ZERO) * upright
	_worn.append(socket)


func show_kit(on: bool) -> void:
	for item in _worn:
		item.visible = on
