extends Node3D

## An interactable that transitions to another scene (boat → sea, dive buoy →
## reef, surface buoy → town). Optionally displays a prop model or a glowing
## marker buoy.

@export var prompt: String = "Press E"
@export var target_scene: String = ""
@export var model_path: String = ""
@export var model_height_m: float = 0.0
@export var make_marker: bool = false
@export var marker_color: Color = Color(0.2, 0.9, 1.0)
@export var hub_spawn_override: Vector3 = Vector3.ZERO
@export var set_spawn: bool = false

var _busy: bool = false


func _ready() -> void:
	add_to_group("interactable")
	if model_path != "" and ResourceLoader.exists(model_path):
		var scene := load(model_path) as PackedScene
		if scene:
			var m := scene.instantiate()
			add_child(m)
			if model_height_m > 0.0:
				ModelUtils.scale_to_height(m, model_height_m)
			ModelUtils.ground_model(m, 0.0)
			ModelUtils.add_per_part_convex_collision(m)
			var meshes := m.find_children("*", "MeshInstance3D", true)
			if meshes.size() > 0:
				var fm := meshes[0] as MeshInstance3D
				if fm and not ModelUtils.has_vertex_normals(fm):
					ModelUtils.generate_normals_for_all(m)
	if make_marker:
		_build_marker()


func _build_marker() -> void:
	# A floating glowing buoy column to draw the eye.
	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.25
	cyl.bottom_radius = 0.35
	cyl.height = 2.2
	post.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = marker_color
	mat.emission_enabled = true
	mat.emission = marker_color
	mat.emission_energy_multiplier = 2.5
	post.material_override = mat
	post.position.y = 1.1
	add_child(post)

	var ball := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	ball.mesh = sph
	ball.material_override = mat
	ball.position.y = 2.4
	add_child(ball)

	var light := OmniLight3D.new()
	light.light_color = marker_color
	light.light_energy = 2.0
	light.omni_range = 8.0
	light.position.y = 2.4
	add_child(light)


func get_prompt() -> String:
	return prompt


func interact(_player: Node) -> void:
	if _busy or target_scene == "":
		return
	_busy = true
	if set_spawn:
		GameManager.hub_spawn = hub_spawn_override
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -4.0)
	GameManager.go_to_scene(target_scene, 0.8)
