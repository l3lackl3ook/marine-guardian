extends Node3D

## Open-sea expedition: pilot the research boat across the water to the glowing
## dive buoy, then dive to the reef.

const HUD_SCENE := "res://scenes/ui/hud.tscn"
var _hud: Node


func _ready() -> void:
	_setup_environment()
	_setup_water()
	_build_backdrop()
	_spawn_boat()
	_build_dive_buoy()
	_spawn_hud()

	AudioManager.play_music_path(GameManager.MUSIC_EXPLORE, -10.0, 1.5)
	AudioManager.play_ambient_path(GameManager.AMB_OCEAN, -12.0)


func _setup_environment() -> void:
	add_child(DaySky.new())


func _setup_water() -> void:
	add_child(BayWater.create())


func _build_backdrop() -> void:
	# Distant islets so the horizon isn't empty (decorative).
	var rock := "res://assets/environment/rocks/sea_rock.glb"
	var palm := "res://assets/environment/vegetation/palm_tree.glb"
	var spots := [
		Vector3(-90, 0, -80), Vector3(110, 0, -60), Vector3(60, 0, -120),
		Vector3(-120, 0, 30), Vector3(95, 0, 70),
	]
	for i in spots.size():
		_place(rock, spots[i], float(i) * 60.0, 9.0)
		_place(palm, spots[i] + Vector3(4, 0, 3), float(i) * 33.0, 7.0)


func _place(model_path: String, pos: Vector3, rot_y_deg: float, height_m: float) -> void:
	if not ResourceLoader.exists(model_path):
		return
	var scene := load(model_path) as PackedScene
	if scene == null:
		return
	var inst := scene.instantiate()
	add_child(inst)
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	if height_m > 0.0:
		ModelUtils.scale_to_height(inst, height_m)
	ModelUtils.ground_model(inst, pos.y)
	var meshes := inst.find_children("*", "MeshInstance3D", true)
	if meshes.size() > 0:
		var fm := meshes[0] as MeshInstance3D
		if fm and not ModelUtils.has_vertex_normals(fm):
			ModelUtils.generate_normals_for_all(inst)


func _spawn_boat() -> void:
	var b := CharacterBody3D.new()
	b.set_script(load("res://scripts/boat.gd"))
	add_child(b)
	b.global_position = Vector3(0, 0, 0)


func _build_dive_buoy() -> void:
	var buoy := Node3D.new()
	buoy.set_script(load("res://scripts/portal.gd"))
	buoy.position = Vector3(0, 0.2, -34)
	buoy.prompt = "Dive here"
	buoy.target_scene = GameManager.SCENE_REEF
	buoy.make_marker = true
	buoy.marker_color = Color(0.3, 1.0, 0.8)
	add_child(buoy)
	buoy.add_to_group("map_marker")
	buoy.set_meta("map_color", Color(0.3, 1.0, 0.7))


func _spawn_hud() -> void:
	var hs := load(HUD_SCENE) as PackedScene
	if hs == null:
		return
	_hud = hs.instantiate()
	add_child(_hud)
	var p := get_tree().get_first_node_in_group("player")
	if _hud.has_method("bind_player"):
		_hud.bind_player(p)
