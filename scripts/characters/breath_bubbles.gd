class_name BreathBubbles
extends GPUParticles3D

## Air from a diver's mouth: a stream while he breathes out, nothing while he
## breathes in, and no bubbles above the water.

const MOUTH := Vector3(0.0, 0.03, 0.14)

var _head := -1
var _skeleton: Skeleton3D


static func from(skeleton: Skeleton3D, surface_y: float) -> BreathBubbles:
	var made := BreathBubbles.new()
	made.name = "BreathBubbles"
	made._skeleton = skeleton
	made._head = skeleton.find_bone("Head")
	made.amount = 46
	made.lifetime = 5.5
	made.local_coords = false
	made.emitting = false
	made.top_level = true
	made.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 18, 12))
	var rise := ShaderMaterial.new()
	rise.shader = preload("res://shaders/bubbles.gdshader")
	rise.set_shader_parameter("surface", surface_y)
	made.process_material = rise
	var skin := QuadMesh.new()
	skin.size = Vector2(0.055, 0.055)
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/bubble_skin.gdshader")
	skin.material = look
	made.draw_pass_1 = skin
	skeleton.add_child(made)
	return made


func _process(_delta: float) -> void:
	if _head >= 0:
		var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head)
		var upright := (_skeleton.global_transform.basis * _skeleton.get_bone_global_pose(_head).basis * _skeleton.get_bone_global_rest(_head).basis.inverse()).orthonormalized()
		global_position = head.origin + upright * MOUTH


func breathe(out: bool) -> void:
	emitting = out
