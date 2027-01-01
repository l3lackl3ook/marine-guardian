extends Node3D

## Underwater dive site — the coral reef. Swim, manage oxygen, and photograph
## the fish to fill the encyclopedia. Surface at the buoy (or when oxygen runs
## out) to return to town.

const PLAYER_SCENE := "res://scenes/player.tscn"
const HUD_SCENE := "res://scenes/ui/hud.tscn"
const SEABED_TEX := "res://assets/textures/nature/seabed_sand.png"
const FLOOR_Y := -13.0
const ENTRY := Vector3(0.0, -4.0, 22.0)
const EXIT := Vector3(2.5, -2.0, 25.0)
const WRECK := Vector3(0.0, FLOOR_Y, -6.0)

var _hud: Node
var _player: Node


func _ready() -> void:
	_setup_environment()
	_make_seabed()
	_build_surface_ceiling()
	_build_reef()
	_build_shipwreck()
	_spawn_fish()
	_spawn_player()
	_spawn_companion()
	_build_surface_buoy()
	_spawn_hud()

	AudioManager.stop_music(0.6)
	AudioManager.play_ambient_path(GameManager.AMB_UNDERWATER, -8.0)
	AudioManager.play_sfx_path(GameManager.SFX_SPLASH, -4.0)
	var net := PhotoSubject.create("net")
	net.position = story_places()["net"]
	add_child(net)
	StoryStage.open(self, "reef")


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.22, 0.34)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.45, 0.55)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.32, 0.45)
	env.fog_density = 0.035
	env.fog_sky_affect = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.15
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Dim sun shafts from the surface
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-70, 20, 0)
	sun.light_color = Color(0.6, 0.85, 0.95)
	sun.light_energy = 0.9
	add_child(sun)


func _make_seabed() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	body.position = Vector3(0, FLOOR_Y, 0)
	var mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(140, 140)
	mesh.mesh = pm
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(SEABED_TEX):
		mat.albedo_texture = load(SEABED_TEX)
		mat.uv1_scale = Vector3(20, 20, 1)
	else:
		mat.albedo_color = Color(0.6, 0.62, 0.5)
	mat.roughness = 1.0
	mesh.material_override = mat
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(140, 1.0, 140)
	col.shape = bs
	col.position.y = -0.5
	body.add_child(col)


func _build_surface_ceiling() -> void:
	# A faint translucent plane at the surface seen from below.
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.8, 0.9, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.material = mat
	mi.position = Vector3(0, 0.0, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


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
	Solid.stand(inst)
	var meshes := inst.find_children("*", "MeshInstance3D", true)
	if meshes.size() > 0:
		var fm := meshes[0] as MeshInstance3D
		if fm and not ModelUtils.has_vertex_normals(fm):
			ModelUtils.generate_normals_for_all(inst)


func _build_reef() -> void:
	var coral := "res://assets/environment/rocks/coral_cluster.glb"
	var rock := "res://assets/environment/rocks/sea_rock.glb"
	var coral_spots := [
		Vector3(-6, FLOOR_Y, -8), Vector3(7, FLOOR_Y, -4), Vector3(-12, FLOOR_Y, 4),
		Vector3(10, FLOOR_Y, 8), Vector3(0, FLOOR_Y, -16), Vector3(-18, FLOOR_Y, -10),
		Vector3(16, FLOOR_Y, -14),
	]
	for i in coral_spots.size():
		_place(coral, coral_spots[i], float(i) * 53.0, randf_range(2.5, 4.0))
	var rock_spots := [
		Vector3(-22, FLOOR_Y, 6), Vector3(20, FLOOR_Y, 2), Vector3(4, FLOOR_Y, 18),
		Vector3(-9, FLOOR_Y, -22),
	]
	for i in rock_spots.size():
		_place(rock, rock_spots[i], float(i) * 80.0, randf_range(3.0, 5.0))


func _build_shipwreck() -> void:
	# A dramatic sunken pirate ship resting on the seabed, surrounded by debris
	# and glittering loot, with the old captain's ghost standing guard ON the
	# deck (placed clear of the hull so he never clips into it).
	var wreck_c := WRECK
	_place("res://assets/environment/structures/shipwreck.glb", wreck_c, -28.0, 8.5)
	_place("res://assets/environment/structures/ship_debris.glb", wreck_c + Vector3(-7, 0, 4), 40.0, 3.0)
	_place("res://assets/environment/structures/ship_debris.glb", wreck_c + Vector3(6, 0, -6), 160.0, 2.6)

	# Loot — treasure chests + scattered glow.
	_place("res://assets/props/containers/treasure_chest.glb", wreck_c + Vector3(2.5, 0.2, 5.0), 20.0, 1.1)
	_place("res://assets/props/containers/treasure_chest.glb", wreck_c + Vector3(-3.0, 0.2, 6.5), -35.0, 1.0)

	# Warm golden glow over the treasure so it reads as precious from afar.
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.4)
	glow.light_energy = 2.4
	glow.omni_range = 12.0
	glow.shadow_enabled = false
	add_child(glow)
	glow.position = wreck_c + Vector3(0, 1.5, 5.5)


func _spawn_fish() -> void:
	var ids := GameManager.SPECIES.keys()
	for sid in ids:
		var count := 1 if sid == "seaturtle" else 2
		for n in count:
			var f := Node3D.new()
			f.set_script(load("res://scripts/fish.gd"))
			f.species_id = sid
			f.position = Vector3(
				randf_range(-20, 20),
				randf_range(FLOOR_Y + 2.0, -3.0),
				randf_range(-20, 20)
			)
			f.wander_radius = 7.0
			add_child(f)
			# Wut the fish spotter reveals marine life on the minimap.
			if GameManager.companion_spots_fish():
				f.add_to_group("map_marker")
				f.set_meta("map_color", Color(0.4, 1.0, 0.9))


func _spawn_player() -> void:
	var ps := load(PLAYER_SCENE) as PackedScene
	if ps == null:
		return
	_player = ps.instantiate()
	_player.mode = 1  # SWIM
	_player.water_level = 0.55
	add_child(_player)
	_player.global_position = ENTRY
	if _player.has_signal("forced_surface"):
		_player.forced_surface.connect(_on_forced_surface)


func _spawn_companion() -> void:
	if not GameManager.has_companion() or not is_instance_valid(_player as Node):
		return
	var f := DiveBuddy.new()
	f.target = _player
	f.swim = true
	add_child(f)
	f.global_position = (_player as Node3D).global_position + Vector3(1.8, 0.4, 1.2)


func _build_surface_buoy() -> void:
	var buoy := Node3D.new()
	buoy.set_script(load("res://scripts/portal.gd"))
	buoy.position = EXIT
	buoy.prompt = "Surface & return to town"
	buoy.target_scene = GameManager.SCENE_HUB
	buoy.make_marker = true
	buoy.marker_color = Color(1.0, 0.85, 0.4)
	buoy.set_spawn = true
	buoy.hub_spawn_override = Vector3(3, 0.3, 26)
	add_child(buoy)
	buoy.add_to_group("map_marker")
	buoy.set_meta("map_color", Color(1.0, 0.85, 0.4))


func _spawn_hud() -> void:
	var hs := load(HUD_SCENE) as PackedScene
	if hs == null:
		return
	_hud = hs.instantiate()
	add_child(_hud)
	if _hud.has_method("bind_player"):
		_hud.bind_player(_player)


## Out of air: up, and back in from the marker with a full tank.
func _on_forced_surface() -> void:
	await _hud.fade_over(func() -> void:
		_player.global_position = ENTRY
		_player.velocity = Vector3.ZERO
		_player.refill_oxygen())
	_hud.show_toast("You went up for air. Your tank is full again.", Color(0.7, 0.95, 1.0))


func story_places() -> Dictionary:
	return {
		"net": WRECK + Vector3(0.0, 4.2, 1.5),
		"turtle": WRECK + Vector3(5.2, 1.6, 4.4),
		"float": WRECK + Vector3(-3.6, 0.1, 6.0),
		"bow": WRECK + Vector3(-7.4, 2.2, 3.2),
		"corner_1": WRECK + Vector3(-6.0, 3.6, 2.2),
		"corner_2": WRECK + Vector3(0.4, 6.4, 0.6),
		"corner_3": WRECK + Vector3(6.4, 3.4, 0.4),
		"corner_4": WRECK + Vector3(2.0, 0.4, 6.4),
		"to_hub": EXIT + Vector3.UP * 0.6,
		"to_interior": EXIT + Vector3.UP * 0.6,
	}
