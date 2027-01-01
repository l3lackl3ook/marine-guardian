extends Node3D

## A glowing dive buoy out on the water. Driving the boat up to it and pressing
## E dives to the reef — but ONLY if the Oxygen Tank is equipped. Otherwise it
## reminds the player to gear up via the inventory.

@export var target_scene: String = ""
@export var marker_color: Color = Color(0.3, 1.0, 0.8)
@export var hub_spawn_override: Vector3 = Vector3(3, 0.2, 18)

var _busy: bool = false


func _ready() -> void:
	add_to_group("dive_spot")
	add_to_group("map_marker")
	set_meta("map_color", Color(0.3, 1.0, 0.7))
	_build_marker()


func _build_marker() -> void:
	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.4
	cyl.height = 2.4
	post.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = marker_color
	mat.emission_enabled = true
	mat.emission = marker_color
	mat.emission_energy_multiplier = 2.8
	post.material_override = mat
	post.position.y = 1.2
	add_child(post)

	var ball := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.55
	sph.height = 1.1
	ball.mesh = sph
	ball.material_override = mat
	ball.position.y = 2.7
	add_child(ball)

	var light := OmniLight3D.new()
	light.light_color = marker_color
	light.light_energy = 2.2
	light.omni_range = 10.0
	light.position.y = 2.7
	add_child(light)


func get_prompt() -> String:
	return "Dive here"


func interact(_who: Node) -> void:
	if _busy or target_scene == "":
		return
	if not GameManager.is_equipped("oxygen_tank"):
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			hud.show_toast("Equip your Oxygen Tank first — press I", Color(1.0, 0.5, 0.4))
		AudioManager.play_sfx_path(GameManager.SFX_OXY_LOW, -6.0)
		return
	_busy = true
	GameManager.hub_spawn = hub_spawn_override
	AudioManager.play_sfx_path(GameManager.SFX_SPLASH, -3.0)
	GameManager.go_to_scene(target_scene, 0.8)
