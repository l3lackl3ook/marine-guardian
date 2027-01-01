class_name WaitSpot
extends Node3D

## A lantern on the pier. Sitting down by it passes the time until dark.

const DUSK := 19.4

var _lamp: OmniLight3D


func _ready() -> void:
	add_to_group("interactable")
	var path := "res://assets/props/clues/pier_lantern.glb"
	if ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		add_child(model)
		ModelUtils.scale_to_height(model, 0.42)
		ModelUtils.ground_model(model, global_position.y)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.72, 0.38)
	_lamp.omni_range = 5.0
	_lamp.light_energy = 1.4
	_lamp.position.y = 0.34
	add_child(_lamp)


func get_prompt() -> String:
	return "Wait for dark"


func interact(_player: Node) -> void:
	remove_from_group("interactable")
	var hud := get_tree().get_first_node_in_group("hud")
	await hud.fade_over(func() -> void: GameManager.skip_to(DUSK))
	add_to_group("interactable")
