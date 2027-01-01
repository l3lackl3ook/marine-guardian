extends Node3D

## A park bench Khem can rest on. The sitter looks along local -Z.

const MODEL := "res://assets/props/furniture/park_bench.glb"
const TOP := 0.46

var _sitter: Node3D = null


func _ready() -> void:
	add_to_group("interactable")
	if ResourceLoader.exists(MODEL):
		add_child((load(MODEL) as PackedScene).instantiate())
	else:
		_build_plain()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 0.9, 0.62)
	shape.shape = box
	shape.position = Vector3(0, 0.45, 0.06)
	body.add_child(shape)


func _build_plain() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.38, 0.22)
	wood.roughness = 0.7
	for i in 3:
		_slat(Vector3(0, TOP - 0.02, -0.14 + i * 0.14), Vector3(1.6, 0.035, 0.11), wood)
	for i in 2:
		_slat(Vector3(0, TOP + 0.2 + i * 0.16, 0.26), Vector3(1.6, 0.09, 0.035), wood)
	for side in [-0.7, 0.7]:
		_slat(Vector3(side, TOP * 0.5, 0.0), Vector3(0.06, TOP, 0.4), wood)


func _slat(at: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	var slat := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	slat.mesh = box
	slat.material_override = material
	slat.position = at
	add_child(slat)


func get_prompt() -> String:
	return "Stand up" if is_instance_valid(_sitter) else "Sit on the bench"


func interact(player: Node) -> void:
	if not player.has_method("sit_on"):
		return
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -10.0)
	if is_instance_valid(_sitter):
		_sitter = null
		player.global_position = to_global(Vector3(0, 0.05, -0.75))
		player.stop_performance()
		return
	_sitter = player as Node3D
	player.sit_on(to_global(Vector3(0, TOP, 0)), global_rotation.y, global_position.y)
	player.interact_prompt.emit("Stand up")
