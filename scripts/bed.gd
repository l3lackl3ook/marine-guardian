extends Node3D

## Khem's dorm bed — sleep to advance to the next morning.

@export var model_path: String = "res://assets/props/furniture/single_bed.glb"
@export var bed_height_m: float = 0.9
var _busy: bool = false


func _ready() -> void:
	add_to_group("interactable")
	if model_path != "" and ResourceLoader.exists(model_path):
		var scene := load(model_path) as PackedScene
		if scene:
			var m := scene.instantiate()
			add_child(m)
			if bed_height_m > 0.0:
				ModelUtils.scale_to_height(m, bed_height_m)
			ModelUtils.ground_model(m, 0.0)
			var meshes := m.find_children("*", "MeshInstance3D", true)
			if meshes.size() > 0:
				var fm := meshes[0] as MeshInstance3D
				if fm and not ModelUtils.has_vertex_normals(fm):
					ModelUtils.generate_normals_for_all(m)


func get_prompt() -> String:
	return "Sleep until morning"


func interact(_player: Node) -> void:
	if _busy:
		return
	_busy = true
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("sleep_transition"):
		hud.sleep_transition()
	else:
		GameManager.sleep()
	await get_tree().create_timer(1.8).timeout
	_busy = false
