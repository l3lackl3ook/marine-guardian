extends Node3D

## A coworker at the Research Center who can be chosen as Khem's expedition
## companion. Talking picks (or stands down) this coworker; only one can be
## active at a time. Each has a distinct role/perk on the next dive.

@export var companion_id: String = ""   # "sun" / "wut" / "taro"
@export var face_yaw_deg: float = 180.0

var _model: Node3D
var _anim: AnimationPlayer


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("map_marker")
	set_meta("map_color", Color(0.4, 0.95, 0.8))
	var mp: Dictionary = GameManager.COMPANIONS.get(companion_id, {})
	var ch: String = String(mp.get("char", ""))
	if ch == "":
		return
	var path := "res://assets/characters/%s/%s.glb" % [ch, ch]
	if not ResourceLoader.exists(path):
		return
	var scene := load(path) as PackedScene
	if scene == null:
		return
	_model = scene.instantiate()
	add_child(_model)
	ModelUtils.scale_to_height(_model, 1.76)
	ModelUtils.ground_model(_model, 0.0)
	rotation.y = deg_to_rad(face_yaw_deg + 180.0)  # rotate self; model keeps baked -Z flip
	var meshes := _model.find_children("*", "MeshInstance3D", true)
	if meshes.size() > 0:
		var fm := meshes[0] as MeshInstance3D
		if fm and not ModelUtils.has_vertex_normals(fm):
			ModelUtils.generate_normals_for_all(_model)
	var anims := "res://assets/characters/%s/%s_animations.tres" % [ch, ch]
	if ResourceLoader.exists(anims):
		_anim = AnimationPlayer.new()
		_model.add_child(_anim)
		var lib := load(anims) as AnimationLibrary
		if lib:
			_anim.add_animation_library("", lib)
			ModelUtils.set_animation_loops(_anim)
			if _anim.has_animation("ual1_Idle_Talking"):
				_anim.play("ual1_Idle_Talking")
			elif _anim.has_animation("ual1_Idle"):
				_anim.play("ual1_Idle")


func get_prompt() -> String:
	var nm := String(GameManager.COMPANIONS.get(companion_id, {}).get("name", "coworker"))
	if GameManager.active_companion == companion_id:
		return "Stand down %s" % nm
	return "Bring %s on the expedition" % nm


func interact(player: Node) -> void:
	# Face the player.
	if player is Node3D:
		var to_p: Vector3 = (player as Node3D).global_position - global_position
		to_p.y = 0
		if to_p.length() > 0.1 and _model:
			rotation.y = atan2(-to_p.x, -to_p.z)  # rotate self; model keeps baked flip
	var info: Dictionary = GameManager.COMPANIONS.get(companion_id, {})
	var nm: String = String(info.get("name", "coworker"))
	var role: String = String(info.get("role", ""))
	var perk: String = String(info.get("perk", ""))
	var hud := get_tree().get_first_node_in_group("hud")

	if GameManager.active_companion == companion_id:
		GameManager.clear_companion()
		if hud and hud.has_method("start_dialogue"):
			hud.start_dialogue(nm, ["No worries — I'll hold the lab down. Come find me when you need me!"])
		if hud and hud.has_method("show_toast"):
			hud.show_toast("%s will stay at the lab." % nm, Color(0.8, 0.9, 1.0))
		return

	GameManager.set_companion(companion_id)
	if hud and hud.has_method("start_dialogue"):
		hud.start_dialogue(nm, [
			"You're taking me on the expedition? Let's go!",
			"%s — %s" % [role, perk],
			"I'll meet you out by the boat. Lead the way!",
		])
	if hud and hud.has_method("show_toast"):
		hud.show_toast("%s joins your expedition!  (%s)" % [nm, role], Color(0.5, 1.0, 0.7))
