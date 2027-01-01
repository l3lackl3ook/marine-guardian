class_name Silt
extends Node3D

## Fine sand that a fin, a hand or a landing fish stirs up from the bottom. It
## rolls outward, hangs in the water, drifts off with the current and settles.

const PUFFS := 7

var _puffs: Array[GPUParticles3D] = []
var _next := 0


static func over(world: Node3D, sand: Color) -> Silt:
	var made := Silt.new()
	made.name = "Silt"
	for i in PUFFS:
		made._puffs.append(made._puff(sand))
	world.add_child(made)
	return made


func _ready() -> void:
	add_to_group("silt")


func _puff(sand: Color) -> GPUParticles3D:
	var made := GPUParticles3D.new()
	made.amount = 26
	made.lifetime = 4.2
	made.one_shot = true
	made.explosiveness = 0.92
	made.emitting = false
	made.local_coords = false
	made.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 5, 8))
	var law := ShaderMaterial.new()
	law.shader = preload("res://shaders/silt.gdshader")
	made.process_material = law
	var cloud := QuadMesh.new()
	cloud.size = Vector2(0.42, 0.42)
	cloud.material = SoftDot.material(sand)
	made.draw_pass_1 = cloud
	add_child(made)
	return made


## `push` is which way the water was thrown, `strength` 0..1.
func stir(at: Vector3, push: Vector3, strength: float) -> void:
	var puff := _puffs[_next]
	_next = (_next + 1) % PUFFS
	puff.global_position = at + Vector3.UP * 0.05
	var law := puff.process_material as ShaderMaterial
	law.set_shader_parameter("push", push.limit_length(1.2))
	law.set_shader_parameter("strength", clampf(strength, 0.15, 1.0))
	puff.restart()
	puff.emitting = true
