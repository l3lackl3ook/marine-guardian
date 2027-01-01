@tool
extends Node3D

## Banhad Bay — a single open-world scene. The cozy coastal town sits on the
## shore; a pier runs out over the water where the research boat is docked.
## Khem walks the town on foot, boards the boat at the pier, and drives out
## across the open bay to a glowing dive buoy — no scene cut between town and
## sea. A warm Thai golden-hour tone with a gentle day/night cycle.

const PLAYER_SCENE := "res://scenes/player.tscn"
const HUD_SCENE := "res://scenes/ui/hud.tscn"
# Only texture-complete PBR models may be used as live harbor vessels. The
# retired Kenney files remain in the repository as non-runtime source assets.
const TEXTURED_RESEARCH_VESSEL := "res://assets/props/harbor/research_launch.glb"
# Retained for inactive legacy helpers; no live scene loads these assets.
const HARBOR_MODEL_DIR := "res://assets/props/harbor/"
const HARBOR_VESSEL_MODELS := {
	"longtail": "res://assets/props/harbor/longtail_fishing.glb",
	"fishing": "res://assets/props/harbor/cabin_fishing.glb",
	"utility": "res://assets/props/harbor/harbor_tug.glb",
	"speed": "res://assets/props/harbor/speedboat.glb",
}

## The sea surface sits just below the land so the shoreline reads cleanly and
## the boat/pier float ON the water rather than hover over sand.
const WATER_Y := BayLand.WATER
const SHORE_Z := 8.0    # land ends here; everything past it is open water

## Residential homes — positions shared with the NPC obstacle registry so
## villagers never wander into a house footprint.
const HOUSES := [
	Vector3(-20, 0, -36), Vector3(20, 0, -36),
	Vector3(-35, 0, -35), Vector3(35, 0, -35),
	Vector3(-50, 0, -42), Vector3(50, 0, -44),
]
const HOUSE_YAWS := [8.0, -8.0, 50.0, -50.0, 35.0, -35.0]

const ISLETS := [
	Vector3(-80, 0, 95), Vector3(95, 0, 75), Vector3(60, 0, 135),
	Vector3(-115, 0, 45), Vector3(125, 0, 130), Vector3(-55, 0, 150),
]

var _hud: Node
var _player: Node3D
var _boat: Node3D
var _sky: DaySky
var _decor: Node3D
# Islet keep-out circles for the boat: Vector3(center_x, center_z, radius).

# --- Editable map layout ---------------------------------------------------
#
# Tesana generated this world at runtime, so its buildings did not exist as
# selectable nodes in game_world.tscn.  The MapLayout children in that scene
# are now the source of truth for every major placeable: select one in the
# Scene tree and use the normal Move/Rotate tools.  The generated world is
# rebuilt from their transforms in both editor preview and at runtime.
const LAYOUT_ROOT := "MapLayout"
const LAYOUT_PICK_META := &"map_layout_marker"
var _preview_layout_revision: int = 0
var _active_layout_marker: String = ""


func _layout_marker(marker_name: String) -> Node3D:
	var layout := get_node_or_null(LAYOUT_ROOT)
	return layout.find_child(marker_name, true, false) as Node3D if layout else null


func _layout_position(marker_name: String, fallback: Vector3) -> Vector3:
	var marker := _layout_marker(marker_name)
	return marker.global_position if marker else fallback


func _layout_yaw(marker_name: String, fallback: float) -> float:
	var marker := _layout_marker(marker_name)
	return marker.global_rotation_degrees.y if marker else fallback


func _tag_layout_node(node: Node) -> void:
	if not _active_layout_marker.is_empty():
		node.set_meta(LAYOUT_PICK_META, _active_layout_marker)


func _layout_revision() -> int:
	var layout := get_node_or_null(LAYOUT_ROOT)
	if layout == null:
		return 0
	var items: PackedStringArray = []
	for child in layout.find_children("*", "Node3D", true, false):
		var marker := child as Node3D
		if marker:
			items.append("%s:%s:%s" % [marker.name, marker.global_position, marker.global_rotation])
	return hash("|".join(items))

## EDITOR PREVIEW — tick this on the HubWorld node in the Inspector to build the
## whole procedural world right in the 3D editor, no Play needed. Untick to
## clear it. Preview nodes are never saved into the scene (they have no owner),
## so this can't corrupt game_world.tscn. NPCs, the boat crew, fish and venue
## interiors only appear at runtime (their scripts run on Play), but the town,
## buildings, pier, terrain, water, trees and islands all show here.
@export var editor_preview: bool = false
var _preview_built := false


func _build_editor_preview() -> void:
	_clear_editor_preview()
	_setup_environment()
	_setup_water()
	_make_ground()
	_build_pier()
	_build_town()
	_build_venues()
	_build_density()
	_build_decor()
	_build_islets()
	_build_walls()
	_build_runtime_preview_proxies()
	_preview_built = true
	_preview_layout_revision = _layout_revision()
	print("[HubWorld] Editor preview built — %d top-level nodes." % get_child_count())


func _clear_editor_preview() -> void:
	for c in get_children():
		# MapLayout is authored in game_world.tscn.  Generated preview children
		# deliberately have no owner, so they can be safely cleared and rebuilt.
		if c.owner == self:
			continue
		remove_child(c)
		c.queue_free()
	_preview_built = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return   # in the editor the `editor_preview` toggle drives the build
	_setup_environment()
	_setup_water()
	_make_ground()
	_build_pier()
	_build_town()
	_build_venues()
	_build_density()
	_build_decor()
	_build_islets()
	_build_walls()
	_spawn_player()
	_spawn_companion()
	_spawn_boat()
	_spawn_dive_spots()
	_spawn_hud()
	GroundNav.survey(self, Rect2(-62.0, -68.0, 124.0, 102.0))

	Story.changed.connect(_follow_story)
	StoryStage.open(self, "hub")
	_follow_story()
	AudioManager.play_music_path(GameManager.MUSIC_EXPLORE, -9.0, 1.5)
	AudioManager.play_ambient_path(GameManager.AMB_OCEAN, -14.0)


func _setup_environment() -> void:
	_sky = DaySky.new()
	add_child(_sky)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		# The world root must never be transformed — a stray rotation on this
		# node tilts the whole procedural world. Keep it pinned to identity so an
		# accidental gizmo drag can't tip everything over again.
		if transform != Transform3D.IDENTITY:
			transform = Transform3D.IDENTITY
		# Drive the preview from here so it fires no matter how `editor_preview`
		# gets toggled (Inspector checkbox or the Tesana editor bridge, which
		# sets properties without calling GDScript setters).
		var layout_revision := _layout_revision()
		if editor_preview and (not _preview_built or layout_revision != _preview_layout_revision):
			_build_editor_preview()
		elif not editor_preview and _preview_built:
			_clear_editor_preview()
		return
	var camera := get_viewport().get_camera_3d()
	var swimming: bool = is_instance_valid(_player) and _player.get("mode") == 1
	_sky.under_water = swimming and camera != null and camera.global_position.y < WATER_Y - 0.02


func _setup_water() -> void:
	var water := BayWater.create()
	water.position = Vector3(0, WATER_Y, 60)
	add_child(water)
	Tread.lay(self, water)
	Silt.over(self, Color(0.80, 0.72, 0.55))


func _make_ground() -> void:
	BayLand.islets.clear()
	for i in ISLETS.size():
		var at := _layout_position("Island_%02d" % (i + 1), ISLETS[i])
		BayLand.islets.append(Vector3(at.x, at.z, 12.0 + float(i % 3) * 4.0))
	var ground := Terrain.lay(self, BayLand.height,
		Terrain.lines([-420.0, 30.0, -180.0, 4.0, -80.0, 1.25, 80.0, 4.0, 180.0, 30.0, 420.0]),
		Terrain.lines([-120.0, 8.0, -84.0, 1.25, -58.0, 6.0, -4.0, 0.75, 32.0, 1.5, 110.0, 3.0, 230.0, 20.0, 480.0]),
		_ground_material())
	ground.set_meta(LAYOUT_PICK_META, "Terrain_Island")
	ground.carry(Rect2(-86.0, -90.0, 172.0, 126.0), 1.0)
	ground.carry(Rect2(-170.0, 34.0, 340.0, 200.0), 2.0)
	_build_seabed()


func _ground_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/bay_ground.gdshader")
	for paint: String in ["sand", "lawn", "earth"]:
		material.set_shader_parameter(paint, load("res://assets/textures/bay/%s.jpg" % paint))
		material.set_shader_parameter(paint + "_bumps", load("res://assets/textures/bay/%s_normal.jpg" % paint))
	material.set_shader_parameter("noise", preload("res://assets/textures/bay/noise.png"))
	material.set_shader_parameter("water", WATER_Y)
	return material


## What open ground is made of here, for feet and fins.
func footing_at(at: Vector3) -> Footing.Kind:
	if at.y < WATER_Y + 0.16:
		return Footing.Kind.WET_SAND
	if BayLand.sandy(at.x, at.z) > 0.5:
		return Footing.Kind.SAND
	return Footing.Kind.STONE if _decor and _decor.on_paving(at) else Footing.Kind.GRASS


## Public terrain query used by the amphibious player controller.
func get_island_ground_y(world_position: Vector3) -> float:
	return BayLand.height(world_position.x, world_position.z)


func _build_seabed() -> void:
	# Underwater dressing near the shore where players will actually dive.
	var rock := "res://assets/environment/rocks/sea_rock.glb"
	var coral := "res://assets/environment/rocks/coral_cluster.glb"
	var spots := [
		[rock, Vector3(-14, -8.0, 30), 2.6], [coral, Vector3(-8, -8.0, 42), 2.0],
		[coral, Vector3(14, -8.0, 36), 2.2], [rock, Vector3(24, -8.0, 52), 3.2],
		[coral, Vector3(2, -8.0, 60), 2.4], [rock, Vector3(-28, -8.0, 55), 2.8],
		[coral, Vector3(34, -8.0, 70), 2.0], [rock, Vector3(-40, -8.0, 75), 3.5],
	]
	for i in spots.size():
		var s: Array = spots[i]
		var marker_name := "Underwater_Decor_%02d" % (i + 1)
		_place(s[0], _on_the_floor(_layout_position(marker_name, s[1])),
			_layout_yaw(marker_name, float(int((s[1] as Vector3).x * 17.0))),
			s[2], false, marker_name)

	# Bay fish — photographable species swimming the shallows.
	var bay_fish := [
		["clownfish", Vector3(-8, -4.0, 38)], ["bluetang", Vector3(12, -5.0, 46)],
		["parrotfish", Vector3(-20, -5.5, 58)], ["angelfish", Vector3(20, -4.5, 64)],
		["butterflyfish", Vector3(0, -3.5, 52)], ["seaturtle", Vector3(-34, -6.0, 80)],
	]
	for i in bay_fish.size():
		var f: Array = bay_fish[i]
		var marker_name := "Underwater_BayFish_%02d" % (i + 1)
		var fish_pos := _layout_position(marker_name, f[1])
		if Engine.is_editor_hint():
			var preview_height := 1.1 if f[0] == "seaturtle" else 0.5
			_place("res://assets/props/misc/fish_%s.glb" % f[0], fish_pos,
				_layout_yaw(marker_name, 0.0), preview_height, false, marker_name)
		else:
			var fish := Node3D.new()
			fish.set_script(load("res://scripts/fish.gd"))
			fish.species_id = f[0]
			fish.position = fish_pos
			fish.set_meta(LAYOUT_PICK_META, marker_name)
			fish.bed = get_island_ground_y
			fish.ceiling = WATER_Y - 0.9
			add_child(fish)


func _on_the_floor(at: Vector3) -> Vector3:
	return Vector3(at.x, get_island_ground_y(at), at.z)


func _build_pier() -> void:
	# A REAL Pattaya-style wooden pier: individual planks (alternating tones),
	# rooted on DRY land (z=2) and running out over the water to the boat,
	# carried on paired posts with rope handrails — not one brown slab.
	var deck := StaticBody3D.new()
	deck.collision_layer = 1
	deck.collision_mask = 0
	deck.set_meta(LAYOUT_PICK_META, "Structure_Pier")
	deck.set_meta(Footing.TAG, Footing.Kind.WOOD)
	add_child(deck)
	deck.position = Vector3(3, -0.12, 17.5)   # deck top at y ≈ 0.03
	deck.position = _layout_position("Structure_Pier", Vector3(3, -0.12, 17.5))
	deck.rotation_degrees.y = _layout_yaw("Structure_Pier", 0.0)
	var deck_w := 3.4
	var deck_len := 31.0   # world z 2 .. 33

	# Planks: alternating light/dark boards reading as real decking.
	var wood_a := StandardMaterial3D.new()
	wood_a.albedo_color = Color(0.58, 0.42, 0.26)
	wood_a.roughness = 0.85
	var wood_b := StandardMaterial3D.new()
	wood_b.albedo_color = Color(0.5, 0.35, 0.2)
	wood_b.roughness = 0.9
	var plank_d := 0.62
	var n_planks := int(deck_len / plank_d)
	for i in n_planks:
		var plank := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(deck_w, 0.12, plank_d - 0.05)
		plank.mesh = pbm
		plank.material_override = wood_a if i % 2 == 0 else wood_b
		plank.position = Vector3(0, 0.09, -deck_len * 0.5 + plank_d * (float(i) + 0.5))
		deck.add_child(plank)
	# Two long side stringers under the planks.
	for sx in [-deck_w * 0.5 + 0.15, deck_w * 0.5 - 0.15]:
		var stringer := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.22, 0.22, deck_len)
		stringer.mesh = sbm
		stringer.material_override = wood_b
		stringer.position = Vector3(sx, -0.05, 0)
		deck.add_child(stringer)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(deck_w, 0.3, deck_len)
	col.shape = bs
	deck.add_child(col)

	# Paired support posts running the FULL length of the deck (right up to the
	# boarding tip), each carrying a two-bar handrail. A player-only collider
	# (layer 3) makes the rail SOLID for Khem — he can't walk through it or off
	# the side — while the script-driven boat (mask 0) ignores it entirely.
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.38, 0.27, 0.17)
	post_mat.roughness = 0.95
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.72, 0.6, 0.4)
	rope_mat.roughness = 1.0
	var post_edge := deck_w * 0.5 + 0.05
	var n_posts := 10
	for zi in n_posts:
		# Evenly spaced from just inside the land end to just shy of the tip.
		var zz := -deck_len * 0.5 + 0.8 + float(zi) * ((deck_len - 1.6) / float(n_posts - 1))
		# Each post runs from ABOVE the deck (carrying the handrail) all the
		# way down INTO the sloping sand — real pilings, not floating rails.
		var gy := _shore_ground_y(17.5 + zz) - 0.5
		var post_h := 0.95 - gy
		for xx in [-post_edge, post_edge]:
			var p := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.09
			cyl.bottom_radius = 0.13
			cyl.height = post_h
			p.mesh = cyl
			p.material_override = post_mat
			p.position = Vector3(xx, 0.95 - post_h * 0.5, zz)
			deck.add_child(p)
	# Two horizontal rails (top + mid) each side. They stop ~1.2 m short of the
	# seaward tip, leaving a clean opening to step across to the boat / dive off.
	var rail_len := deck_len - 1.2
	var rail_cz := -0.3
	for sx in [-post_edge, post_edge]:
		for ry in [0.86, 0.52]:
			var rail := MeshInstance3D.new()
			var rbm := CylinderMesh.new()
			rbm.top_radius = 0.04
			rbm.bottom_radius = 0.04
			rbm.height = rail_len
			rail.mesh = rbm
			rail.material_override = rope_mat
			rail.rotation_degrees.x = 90
			rail.position = Vector3(sx, ry, rail_cz)
			deck.add_child(rail)
	# Solid, player-only guard rails (collision layer 3 = bit value 4).
	var guard := StaticBody3D.new()
	guard.collision_layer = 4
	guard.collision_mask = 0
	deck.add_child(guard)
	for sx in [-deck_w * 0.5, deck_w * 0.5]:
		var gc := CollisionShape3D.new()
		var gb := BoxShape3D.new()
		gb.size = Vector3(0.16, 0.95, rail_len)
		gc.shape = gb
		gc.position = Vector3(sx, 0.55, rail_cz)
		guard.add_child(gc)

	_moor_boats()
	_build_harbor_facilities()


## Height of the continuous island shore at the pier centre line.
func _shore_ground_y(z: float) -> float:
	return get_island_ground_y(Vector3(0.0, 0.0, z))


## A mixed working waterfront using authored CC0 GLB vessels. The vessel root
## keeps the old marker names and bobbing behaviour, while the visible hulls are
## real external assets rather than runtime BoxMesh/CylinderMesh assemblies.
func _moor_boats() -> void:
	var vessels := [
		{"id": "Boat_Fishing_01", "kind": "longtail", "pos": Vector3(9.5, 0, 23.7), "yaw": 34.0, "paint": Color(0.08, 0.48, 0.58), "name": "SRI KOH"},
		{"id": "Boat_Fishing_02", "kind": "fishing", "pos": Vector3(-5.5, 0, 28.4), "yaw": -58.0, "paint": Color(0.84, 0.37, 0.2), "name": "BLUE FIN"},
		{"id": "Boat_Harbor_03", "kind": "utility", "pos": Vector3(12.8, 0, 35.4), "yaw": 20.0, "paint": Color(0.92, 0.72, 0.12), "name": "KOH SURVEY"},
		{"id": "Boat_Harbor_04", "kind": "speed", "pos": Vector3(-8.0, 0, 38.5), "yaw": -26.0, "paint": Color(0.2, 0.55, 0.9), "name": "SEA SWIFT"},
	]
	for entry in vessels:
		var marker_name: String = entry["id"]
		var kind: String = entry["kind"]
		var fallback_pos: Vector3 = entry["pos"] as Vector3
		var fallback_yaw: float = float(entry["yaw"])
		var paint: Color = entry["paint"] as Color
		var vessel_name: String = entry["name"]
		_build_harbor_vessel(
			kind, _layout_position(marker_name, fallback_pos),
			_layout_yaw(marker_name, fallback_yaw), paint, vessel_name, marker_name)


func _build_harbor_vessel(kind: String, pos: Vector3, yaw_deg: float, paint: Color, vessel_name: String, marker_name: String) -> void:
	var root := Node3D.new()
	root.name = marker_name
	root.set_script(load("res://scripts/harbor_vessel.gd"))
	root.set_meta(LAYOUT_PICK_META, marker_name)
	add_child(root)
	root.position = Vector3(pos.x, WATER_Y - 0.11, pos.z)
	root.rotation_degrees.y = yaw_deg
	var model_path: String = str(HARBOR_VESSEL_MODELS.get(kind, ""))
	var height_m := 1.3
	match kind:
		"fishing":
			height_m = 1.6
		"utility":
			height_m = 1.75
		"speed":
			height_m = 1.15
	var visual := _attach_harbor_model(root, model_path, height_m, paint)
	if visual == null:
		push_warning("Harbor vessel asset missing: %s" % model_path)
		return
	_harbor_label(root, vessel_name, Vector3(0.0, 0.35, 0.0), 180.0, Color(0.04, 0.12, 0.16))


## Instantiate an imported GLB beneath an existing layout/bobbing root. The
## model stays visual-only: game collision remains deliberately simple and
## stable instead of generating costly concave collision from a display mesh.
func _attach_harbor_model(parent: Node3D, model_path: String, height_m: float, tint: Color = Color.WHITE) -> Node3D:
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		return null
	var scene := load(model_path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.name = "ExternalHarborModel"
	parent.add_child(inst)
	ModelUtils.scale_to_height(inst, height_m)
	ModelUtils.ground_model(inst, 0.0)
	if tint != Color.WHITE:
		ModelUtils.apply_tint(inst, tint)
	var meshes := inst.find_children("*", "MeshInstance3D", true)
	if not meshes.is_empty():
		var first_mesh := meshes[0] as MeshInstance3D
		if first_mesh and not ModelUtils.has_vertex_normals(first_mesh):
			ModelUtils.generate_normals_for_all(inst)
	return inst


## Floating pontoons with cleats and rubber fenders give the fleet a place to
## berth. They carry a person and move with the water.
func _build_harbor_facilities() -> void:
	var east := _layout_position("HarborDockEast", Vector3(7.85, 0.0, 24.4))
	east.y = WATER_Y + 0.16
	_build_floating_dock("HarborDockEast", east, 1.25, 8.8, _layout_yaw("HarborDockEast", 0.0))
	var west := _layout_position("HarborDockWest", Vector3(-2.75, 0.0, 32.3))
	west.y = WATER_Y + 0.16
	_build_floating_dock("HarborDockWest", west, 1.25, 10.2, _layout_yaw("HarborDockWest", 0.0))
	# Do not show the old fuel station: its community GLB has no material or
	# texture data. A replacement must pass the PBR validation gate first.


func _build_floating_dock(label: String, pos: Vector3, width: float, length: float, yaw_deg: float) -> void:
	var root := Moored.tie(self, label, pos, deg_to_rad(yaw_deg), length, width, 2.2, 0.16)
	root.set_meta(LAYOUT_PICK_META, label)
	root.set_meta(Footing.TAG, Footing.Kind.WOOD)
	root.add_box(Vector3.DOWN * 0.09, Vector3(width, 0.28, length))
	_pontoons[label] = root
	var wood_a := _boat_material(Color(0.54, 0.38, 0.22), 0.9)
	var wood_b := _boat_material(Color(0.43, 0.29, 0.16), 0.93)
	var float_mat := _boat_material(Color(0.17, 0.38, 0.5), 0.6)
	var steel := _boat_material(Color(0.42, 0.45, 0.47), 0.3, 0.7)
	var plank_depth := 0.48
	var plank_count := int(length / plank_depth)
	for i in plank_count:
		_harbor_box(root, "Plank", Vector3(0.0, 0.0, -length * 0.5 + plank_depth * (i + 0.5)),
			Vector3(width, 0.1, plank_depth - 0.035), wood_a if i % 2 == 0 else wood_b)
	for x in [-width * 0.28, width * 0.28]:
		for z in [-length * 0.34, 0.0, length * 0.34]:
			var float_barrel := _harbor_cylinder(root, "Float", 0.18, 0.7, Vector3(x, -0.22, z), float_mat)
			float_barrel.rotation_degrees.z = 90.0
	# Mooring cleats and black fenders create useful small-scale depth at the
	# same camera distance where a simple box dock otherwise looks synthetic.
	for z in [-length * 0.39, length * 0.39]:
		for x in [-width * 0.36, width * 0.36]:
			_harbor_cylinder(root, "Cleat", 0.042, 0.11, Vector3(x, 0.105, z), steel)
			var cross := _harbor_box(root, "CleatCross", Vector3(x, 0.16, z), Vector3(0.18, 0.04, 0.04), steel)
			cross.rotation.y = deg_to_rad(25.0)
	for z in [-length * 0.25, length * 0.25]:
		for x in [-width * 0.55, width * 0.55]:
			var fender := MeshInstance3D.new()
			var fender_mesh := TorusMesh.new()
			fender_mesh.inner_radius = 0.09
			fender_mesh.outer_radius = 0.15
			fender.mesh = fender_mesh
			fender.material_override = _boat_material(Color(0.08, 0.1, 0.11), 0.75)
			fender.position = Vector3(x, -0.05, z)
			fender.rotation_degrees.z = 90.0
			root.add_child(fender)


func _build_fuel_point(pos: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.name = "HarborFuelPoint"
	root.set_meta(LAYOUT_PICK_META, "HarborFuelPoint")
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	root.add_to_group("marine_fuel")
	add_child(root)
	var pump := _attach_harbor_model(root, HARBOR_MODEL_DIR + "marine_fuel_pump.glb", 2.05, Color(0.2, 0.48, 0.8))
	if pump == null:
		push_warning("Marine fuel pump asset missing")
	var sign := Label3D.new()
	sign.text = "MARINE FUEL"
	sign.font_size = 42
	sign.pixel_size = 0.0016
	sign.outline_size = 5
	sign.outline_modulate = Color(1.0, 1.0, 1.0)
	sign.modulate = Color(0.03, 0.12, 0.16)
	sign.position = Vector3(0.0, 2.2, 0.0)
	root.add_child(sign)
	_build_fuel_attendant(root)


func _build_fuel_attendant(fuel_root: Node3D) -> void:
	var model_path := HARBOR_MODEL_DIR + "fuel_attendant.glb"
	if Engine.is_editor_hint():
		var preview := _attach_harbor_model(fuel_root, model_path, 1.78, Color(0.94, 0.72, 0.18))
		if preview:
			preview.name = "FuelAttendantPreview"
			preview.position = Vector3(1.35, 0.0, 0.25)
		return
	if not ResourceLoader.exists(model_path):
		push_warning("Fuel attendant asset missing")
		return
	var attendant := Node3D.new()
	attendant.name = "MarineFuelAttendant"
	attendant.set_script(load("res://scripts/npc.gd"))
	attendant.position = Vector3(1.35, 0.0, 0.25)
	attendant.display_name = "Niran"
	attendant.model_path = model_path
	attendant.anims_path = ""
	attendant.prompt = "Talk to the marine fuel attendant"
	attendant.face_yaw_deg = 140.0
	attendant.lines = PackedStringArray([
		"Welcome to the marina. Bring your boat alongside the blue pump and press E to refuel.",
		"I keep the dock clear and the fuel line ready for every research trip.",
	])
	fuel_root.add_child(attendant)


## Common hull language: a lower painted displacement hull, raised gunwales,
## and a separate deck. Every boat points toward -Z, matching the player boat.
func _harbor_hull(root: Node3D, kind: String, paint: Color) -> Node3D:
	var dims := Vector2(1.4, 4.4)
	match kind:
		"longtail":
			dims = Vector2(0.95, 4.9)
		"fishing":
			dims = Vector2(1.85, 5.6)
		"utility":
			dims = Vector2(1.7, 5.1)
		"speed":
			dims = Vector2(1.55, 4.5)
	var beam := dims.x
	var length := dims.y
	var hull_mat := _boat_material(paint, 0.55)
	var trim_mat := _boat_material(paint.lightened(0.2), 0.42)
	var deck_mat := _boat_material(Color(0.5, 0.34, 0.2), 0.82)
	# Deep centre body, plus two converging bow rails that make the silhouette
	# read as a hull rather than a floating rectangular crate.
	_harbor_box(root, "Hull", Vector3(0.0, 0.0, 0.27), Vector3(beam, 0.54, length - 1.1), hull_mat)
	for side in [-1.0, 1.0]:
		var bow_panel := _harbor_box(root, "Bow", Vector3(side * beam * 0.24, 0.03, -length * 0.5 + 0.5), Vector3(0.12, 0.53, 1.65), hull_mat)
		bow_panel.rotation_degrees.y = side * 38.0
	_harbor_box(root, "Deck", Vector3(0.0, 0.31, 0.08), Vector3(beam - 0.22, 0.1, length - 0.75), deck_mat)
	for side in [-1.0, 1.0]:
		_harbor_box(root, "Gunwale", Vector3(side * (beam * 0.5 - 0.05), 0.48, 0.05), Vector3(0.09, 0.22, length - 0.58), trim_mat)
	_harbor_box(root, "Transom", Vector3(0.0, 0.48, length * 0.5 - 0.29), Vector3(beam - 0.05, 0.22, 0.09), trim_mat)
	var deck_root := Node3D.new()
	deck_root.name = "DeckPlan"
	root.add_child(deck_root)
	return deck_root


func _build_longtail(root: Node3D, deck: Node3D, vessel_name: String) -> void:
	var wood := _boat_material(Color(0.55, 0.32, 0.16), 0.85)
	var canopy := _boat_material(Color(0.2, 0.28, 0.32), 0.65)
	var steel := _boat_material(Color(0.45, 0.47, 0.48), 0.35, 0.72)
	# Low long-tail passenger benches and a simple canvas sun shade.
	for z in [-0.25, 0.65]:
		_harbor_box(deck, "Bench", Vector3(0.0, 0.46, z), Vector3(0.76, 0.1, 0.32), wood)
	for x in [-0.32, 0.32]:
		_harbor_box(deck, "CanopyPost", Vector3(x, 1.0, -0.22), Vector3(0.035, 1.2, 0.035), steel)
	_harbor_box(deck, "Canopy", Vector3(0.0, 1.6, -0.22), Vector3(0.88, 0.05, 1.4), canopy)
	# Long-tail engine and exposed prop shaft: defining detail of the local boat.
	_harbor_box(deck, "Engine", Vector3(0.0, 0.7, 1.92), Vector3(0.38, 0.58, 0.42), canopy)
	var shaft := _harbor_cylinder(deck, "PropShaft", 0.024, 1.65, Vector3(0.0, 0.28, 2.67), steel)
	shaft.rotation.x = deg_to_rad(72.0)
	_harbor_label(root, vessel_name, Vector3(0.5, 0.12, 0.55), 90.0, Color(0.95, 0.95, 0.88))


func _build_fishing_boat(root: Node3D, deck: Node3D, vessel_name: String) -> void:
	var white := _boat_material(Color(0.9, 0.91, 0.88), 0.46)
	var glass := _boat_material(Color(0.09, 0.32, 0.38), 0.2, 0.15)
	var steel := _boat_material(Color(0.55, 0.58, 0.58), 0.32, 0.75)
	var net := _boat_material(Color(0.16, 0.35, 0.28), 0.9)
	# Wheelhouse with dark window band; it instantly differentiates a working
	# fishing boat from an open leisure hull.
	_harbor_box(deck, "Wheelhouse", Vector3(0.0, 0.88, -0.72), Vector3(1.18, 1.0, 1.2), white)
	_harbor_box(deck, "Windshield", Vector3(0.0, 1.12, -1.34), Vector3(0.94, 0.38, 0.025), glass)
	for side in [-1.0, 1.0]:
		_harbor_box(deck, "SideWindow", Vector3(side * 0.6, 1.12, -0.72), Vector3(0.025, 0.36, 0.65), glass)
	_harbor_box(deck, "CabinRoof", Vector3(0.0, 1.42, -0.72), Vector3(1.35, 0.08, 1.35), white)
	_harbor_cylinder(deck, "Mast", 0.026, 1.25, Vector3(0.0, 2.0, -0.7), steel)
	_harbor_box(deck, "Radar", Vector3(0.0, 2.48, -0.7), Vector3(0.46, 0.04, 0.08), steel)
	_harbor_box(deck, "NetCrate", Vector3(-0.35, 0.51, 1.15), Vector3(0.52, 0.28, 0.58), net)
	var net_drum := _harbor_cylinder(deck, "NetDrum", 0.18, 0.62, Vector3(0.5, 0.7, 1.18), steel)
	net_drum.rotation.z = deg_to_rad(90.0)
	_harbor_life_ring(deck, Vector3(-0.97, 0.94, -0.4))
	_harbor_label(root, vessel_name, Vector3(0.96, 0.1, 0.65), 90.0, Color(1.0, 1.0, 1.0))


func _build_utility_boat(root: Node3D, deck: Node3D, vessel_name: String) -> void:
	var white := _boat_material(Color(0.92, 0.94, 0.94), 0.44)
	var teal := _boat_material(Color(0.04, 0.42, 0.5), 0.38)
	var glass := _boat_material(Color(0.08, 0.28, 0.36), 0.2, 0.12)
	var steel := _boat_material(Color(0.58, 0.62, 0.64), 0.28, 0.8)
	# Compact survey tender: real enclosed console, radar, sampling case and
	# a stern A-frame/winch for deploying a small sensor package.
	_harbor_box(deck, "Console", Vector3(0.0, 0.78, -0.88), Vector3(1.05, 0.78, 0.9), white)
	_harbor_box(deck, "Windshield", Vector3(0.0, 1.02, -1.34), Vector3(0.84, 0.34, 0.03), glass)
	_harbor_box(deck, "Roof", Vector3(0.0, 1.25, -0.88), Vector3(1.28, 0.07, 1.15), teal)
	for side in [-1.0, 1.0]:
		_harbor_box(deck, "RoofPost", Vector3(side * 0.5, 0.84, -1.24), Vector3(0.04, 0.84, 0.04), steel)
	_harbor_cylinder(deck, "Antenna", 0.018, 0.8, Vector3(0.0, 1.68, -0.9), steel)
	_harbor_box(deck, "Radar", Vector3(0.0, 2.05, -0.9), Vector3(0.5, 0.035, 0.07), steel)
	_harbor_box(deck, "SampleCase", Vector3(-0.38, 0.48, 0.72), Vector3(0.5, 0.22, 0.48), white)
	var sonar_drum := _harbor_cylinder(deck, "SonarDrum", 0.15, 0.5, Vector3(0.4, 0.62, 0.8), teal)
	sonar_drum.rotation.z = deg_to_rad(90.0)
	for side in [-1.0, 1.0]:
		var frame := _harbor_cylinder(deck, "AFrame", 0.025, 0.95, Vector3(side * 0.54, 0.92, 1.62), steel)
		frame.rotation.z = side * deg_to_rad(22.0)
	_harbor_label(root, vessel_name, Vector3(0.9, 0.1, 0.55), 90.0, Color(0.05, 0.36, 0.43))


func _build_speedboat(root: Node3D, deck: Node3D, vessel_name: String) -> void:
	var white := _boat_material(Color(0.94, 0.95, 0.95), 0.42)
	var glass := _boat_material(Color(0.05, 0.22, 0.3), 0.18, 0.1)
	var dark := _boat_material(Color(0.12, 0.15, 0.17), 0.38, 0.42)
	_harbor_box(deck, "Dash", Vector3(0.0, 0.72, -0.78), Vector3(1.06, 0.54, 0.62), white)
	var windscreen := _harbor_box(deck, "Windscreen", Vector3(0.0, 1.03, -1.03), Vector3(0.94, 0.32, 0.03), glass)
	windscreen.rotation.x = deg_to_rad(-18.0)
	for x in [-0.35, 0.35]:
		_harbor_box(deck, "Seat", Vector3(x, 0.52, 0.22), Vector3(0.48, 0.16, 0.55), dark)
	_harbor_box(deck, "Outboard", Vector3(0.0, 0.77, 1.88), Vector3(0.43, 0.7, 0.34), dark)
	_harbor_life_ring(deck, Vector3(-0.77, 0.68, 0.25))
	_harbor_label(root, vessel_name, Vector3(0.82, 0.08, 0.35), 90.0, Color(0.06, 0.22, 0.48))


func _boat_material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _harbor_box(parent: Node3D, label: String, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = center
	parent.add_child(mesh_instance)
	return mesh_instance


func _harbor_cylinder(parent: Node3D, label: String, radius: float, height: float, center: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = label
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = center
	parent.add_child(mesh_instance)
	return mesh_instance


func _harbor_life_ring(parent: Node3D, center: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.09
	mesh.outer_radius = 0.16
	ring.mesh = mesh
	ring.material_override = _boat_material(Color(0.95, 0.34, 0.08), 0.5)
	ring.position = center
	ring.rotation_degrees.z = 90.0
	parent.add_child(ring)


func _harbor_label(parent: Node3D, text: String, center: Vector3, yaw: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 42
	label.pixel_size = 0.0016
	label.modulate = color
	label.outline_size = 6
	label.outline_modulate = Color(1.0, 1.0, 1.0)
	label.position = center
	label.rotation_degrees.y = yaw
	parent.add_child(label)


func _place(model_path: String, pos: Vector3, rot_y_deg: float, height_m: float, collide: bool = true, marker_name: String = "") -> void:
	if not ResourceLoader.exists(model_path):
		return
	var scene := load(model_path) as PackedScene
	if scene == null:
		return
	var inst := scene.instantiate()
	add_child(inst)
	if not marker_name.is_empty():
		inst.set_meta(LAYOUT_PICK_META, marker_name)
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	if height_m > 0.0:
		ModelUtils.scale_to_height(inst, height_m)
	ModelUtils.ground_model(inst, pos.y)
	if collide:
		Solid.stand(inst)
	var meshes := inst.find_children("*", "MeshInstance3D", true)
	if meshes.size() > 0:
		var fm := meshes[0] as MeshInstance3D
		if fm and not ModelUtils.has_vertex_normals(fm):
			ModelUtils.generate_normals_for_all(inst)


func _build_town() -> void:
	# A few ESSENTIAL, high-quality buildings only — the cluttered filler is gone.
	_build_research_center(_layout_position("Structure_ResearchCenter", Vector3(0, 0, -47)))
	_place("res://assets/environment/buildings/dive_shop.glb", _layout_position("Structure_DiveShop", Vector3(-26, 0, -8)), _layout_yaw("Structure_DiveShop", 55.0), 5.0, true, "Structure_DiveShop")
	# The boat shop is a boat-hull building — beached on the sand by the shore
	# where it reads naturally, and well clear of the street it used to block.
	_place("res://assets/environment/buildings/boat_shop.glb", _layout_position("Structure_BoatShop", Vector3(31, 0, 2)), _layout_yaw("Structure_BoatShop", 205.0), 5.5, true, "Structure_BoatShop")
	# Aunty Som's market stall — code-built (the GLB rendered as an untextured
	# pink block), with wooden posts and a striped awning.
	_build_market_stall(_layout_position("Structure_Market", Vector3(13, 0, -3)), _layout_yaw("Structure_Market", -20.0))

	# Shop props / decoration
	_place("res://assets/props/items/oxygen_tank.glb", _layout_position("Prop_OxygenTank01", Vector3(-23.5, 0, -4.5)), _layout_yaw("Prop_OxygenTank01", 0.0), 0.95, true, "Prop_OxygenTank01")
	_place("res://assets/props/items/oxygen_tank.glb", _layout_position("Prop_OxygenTank02", Vector3(-22.3, 0, -5.4)), _layout_yaw("Prop_OxygenTank02", 40.0), 0.95, true, "Prop_OxygenTank02")
	_place("res://assets/props/containers/fruit_crate.glb", _layout_position("Prop_MarketCrate01", Vector3(11.0, 0, -4.6)), _layout_yaw("Prop_MarketCrate01", 10.0), 0.8, true, "Prop_MarketCrate01")
	_place("res://assets/props/containers/fruit_crate.glb", _layout_position("Prop_MarketCrate02", Vector3(14.8, 0, -4.9)), _layout_yaw("Prop_MarketCrate02", 35.0), 0.8, true, "Prop_MarketCrate02")
	# Working-pier dressing: catch crates beside Uncle Ravi's fishing spot.
	_place("res://assets/props/containers/fruit_crate.glb", _layout_position("Prop_PierCrate01", Vector3(1.9, 0.04, 27.0)), _layout_yaw("Prop_PierCrate01", 55.0), 0.7, true, "Prop_PierCrate01")
	_place("res://assets/props/containers/fruit_crate.glb", _layout_position("Prop_PierCrate02", Vector3(2.1, 0.04, 21.5)), _layout_yaw("Prop_PierCrate02", -15.0), 0.7, true, "Prop_PierCrate02")

	var palm := "res://assets/environment/vegetation/palm_tree.glb"
	var palm_spots := [
		Vector3(-33, 0, -16), Vector3(34, 0, -5), Vector3(-27, 0, 4),
		Vector3(22, 0, 3), Vector3(-38, 0, -42), Vector3(38, 0, -42),
	]
	for i in palm_spots.size():
		var marker_name := "Prop_Palm%02d" % (i + 1)
		var spot := _layout_position(marker_name, palm_spots[i])
		_place(palm, spot, _layout_yaw(marker_name, float(i) * 47.0), 6.5, false, marker_name)
		Solid.post(self, spot, 0.2, 5.0)

	_build_npcs()


## A charming hand-built market stall: wooden counter + posts and a red/cream
## striped awning. One cheap box collider under the counter (web-safe).
func _build_market_stall(pos: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	add_child(root)
	root.set_meta(LAYOUT_PICK_META, "Structure_Market")
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	var wood := Color(0.5, 0.36, 0.22)
	var wood_dark := Color(0.4, 0.28, 0.17)

	# Counter (solid) + a produce shelf on top.
	_stall_box(root, Vector3(0, 0.5, 0.8), Vector3(3.2, 1.0, 1.1), wood, true)
	_stall_box(root, Vector3(0, 1.06, 0.75), Vector3(3.0, 0.12, 0.9), wood_dark, false)
	# Four corner posts holding the awning.
	for xx in [-1.5, 1.5]:
		_stall_box(root, Vector3(xx, 1.1, -0.7), Vector3(0.14, 2.2, 0.14), wood_dark, false)
		_stall_box(root, Vector3(xx, 1.25, 1.25), Vector3(0.14, 2.5, 0.14), wood_dark, false)
	# Sloped striped awning.
	var awning := Node3D.new()
	root.add_child(awning)
	awning.position = Vector3(0, 2.42, 0.25)
	awning.rotation_degrees.x = -12.0
	for i in 5:
		var c := Color(0.85, 0.3, 0.25) if i % 2 == 0 else Color(0.96, 0.93, 0.85)
		var strip := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.66, 0.05, 2.5)
		strip.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 0.9
		strip.material_override = mat
		awning.add_child(strip)
		strip.position = Vector3(-1.32 + float(i) * 0.66, 0, 0)


func _stall_box(parent: Node3D, center: Vector3, size: Vector3, color: Color, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mi.material_override = mat
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		parent.add_child(body)
		body.position = center
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		col.shape = bs
		body.add_child(col)
	else:
		parent.add_child(mi)
		mi.position = center


## The Research Center: a single high-quality facility model placed perfectly
## flat and flush on the ground, with a cheap box collider (NOT trimesh — that
## crashes web exports) around its mass, plus a clean code-built entrance portico
## (glass doors, canopy, shallow steps) so the door trigger lines up exactly with
## a walkable front entrance.
func _build_research_center(center: Vector3) -> void:
	_active_layout_marker = "Structure_ResearchCenter"
	# Fully CODE-BUILT marine research centre. The previous imported GLB kept
	# floating above the terrain and was unreliable, so the facility is now
	# assembled from grounded primitives: a flush foundation plinth, a white +
	# teal two-tier marine-lab massing with glass window bands, and the walkable
	# portico. Every solid box carries its own web-safe box collider.
	var cx := center.x
	var white := Color(0.95, 0.96, 0.97)
	var teal := Color(0.13, 0.45, 0.55)

	var main_depth := 14.0
	var front_z := center.z + main_depth * 0.5    # +Z face toward town (-40)
	var tier_z := center.z - 2.0                   # upper tier set back from front

	# Foundation plinth — flush on the ground so the base never appears to float.
	_ebox(Vector3(cx, 0.2, center.z), Vector3(21.0, 0.4, 15.0), Color(0.62, 0.63, 0.64), true)
	# Ground-floor block (sits on the plinth: bottom at y = 0.4).
	_ebox(Vector3(cx, 4.2, center.z), Vector3(20.0, 7.6, main_depth), white, true)
	# Set-back upper tier (sits on the block top at y = 8.0).
	_ebox(Vector3(cx, 9.7, tier_z), Vector3(14.0, 3.4, 9.0), white, true)
	# Teal parapet caps + a mid-height accent band (cosmetic, protrude slightly).
	_ebox(Vector3(cx, 8.15, center.z), Vector3(20.4, 0.5, 14.4), teal, false)
	_ebox(Vector3(cx, 11.5, tier_z), Vector3(14.4, 0.4, 9.4), teal, false)
	_ebox(Vector3(cx, 5.6, center.z), Vector3(20.3, 0.5, 14.3), teal, false)

	# Glass window bands (cosmetic — no collision).
	_glass_panel(Vector3(cx - 6.2, 4.2, front_z + 0.06), Vector3(5.6, 4.4, 0.1))   # front left
	_glass_panel(Vector3(cx + 6.2, 4.2, front_z + 0.06), Vector3(5.6, 4.4, 0.1))   # front right
	_glass_panel(Vector3(cx, 6.9, front_z + 0.06), Vector3(15.0, 1.3, 0.1))        # clerestory
	_glass_panel(Vector3(cx, 9.7, tier_z + 4.55), Vector3(11.0, 1.8, 0.1))         # upper tier
	_glass_panel(Vector3(cx - 10.06, 4.2, center.z), Vector3(0.1, 3.2, 9.0))       # west side
	_glass_panel(Vector3(cx + 10.06, 4.2, center.z), Vector3(0.1, 3.2, 9.0))       # east side

	_build_entrance(cx, front_z)
	_active_layout_marker = ""


## Single cheap box collider around the building mass (web-safe; no trimesh).
func _building_box(ab: AABB) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	body.global_position = ab.position + ab.size * 0.5
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	# Pull the south (front) face back a touch so the portico/steps stay clear.
	bs.size = Vector3(ab.size.x, max(ab.size.y, 4.0), max(ab.size.z - 1.0, 1.0))
	col.shape = bs
	body.add_child(col)


## Clean, walkable entrance built from primitives at the model's front face.
func _build_entrance(cx: float, front_z: float) -> void:
	var white := Color(0.96, 0.97, 0.98)
	var teal := Color(0.13, 0.45, 0.55)

	# Stone porch slab (flush, walkable).
	_ebox(Vector3(cx, 0.06, front_z + 2.2), Vector3(7.0, 0.12, 5.0), Color(0.7, 0.68, 0.62), true)
	# Two shallow cosmetic steps in front (negligible height — easy to walk over).
	_ebox(Vector3(cx, 0.05, front_z + 5.0), Vector3(7.6, 0.1, 0.7), Color(0.66, 0.64, 0.58), true)
	_ebox(Vector3(cx, 0.10, front_z + 4.4), Vector3(7.2, 0.1, 0.7), Color(0.7, 0.68, 0.62), true)

	# Flanking pillars.
	_ebox(Vector3(cx - 2.6, 1.5, front_z + 0.4), Vector3(0.5, 3.0, 0.5), white, true)
	_ebox(Vector3(cx + 2.6, 1.5, front_z + 0.4), Vector3(0.5, 3.0, 0.5), white, true)
	# Canopy beam + teal fascia over the doorway.
	_ebox(Vector3(cx, 3.1, front_z + 1.2), Vector3(6.2, 0.4, 2.4), white, false)
	_ebox(Vector3(cx, 2.8, front_z + 2.4), Vector3(6.2, 0.35, 0.1), teal, false)
	# Glass double doors set at the front face.
	_glass_panel(Vector3(cx - 0.75, 1.2, front_z + 0.1), Vector3(1.4, 2.4, 0.08))
	_glass_panel(Vector3(cx + 0.75, 1.2, front_z + 0.1), Vector3(1.4, 2.4, 0.08))

	# Sign.
	var sign_label := Label3D.new()
	sign_label.text = "MARINE RESEARCH CENTER"
	sign_label.font_size = 96
	sign_label.modulate = teal
	sign_label.outline_size = 18
	sign_label.outline_modulate = Color(1, 1, 1)
	sign_label.pixel_size = 0.006
	sign_label.position = Vector3(cx, 3.55, front_z + 0.5)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(sign_label)

	# Entrance trigger — directly in front of the glass doors, on the porch.
	# Skipped in the editor preview (portal + GameManager are runtime-only).
	if not Engine.is_editor_hint():
		var door := Node3D.new()
		door.set_script(load("res://scripts/portal.gd"))
		door.position = Vector3(cx, 0.0, front_z + 1.4)
		door.prompt = "Enter the Research Center"
		door.target_scene = GameManager.SCENE_INTERIOR
		add_child(door)
		_mark(door, Color(0.3, 0.7, 1.0))


func _ebox(center: Vector3, size: Vector3, color: Color, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mi.material_override = mat
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		_tag_layout_node(body)
		body.position = center
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		col.shape = bs
		body.add_child(col)
	else:
		mi.position = center
		add_child(mi)
		_tag_layout_node(mi)


func _glass_panel(center: Vector3, size: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.78, 0.88, 0.4)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.05
	mat.metallic = 0.4
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_tag_layout_node(mi)


func _world_aabb(node: Node3D) -> AABB:
	var combined := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true):
		var mi := child as MeshInstance3D
		if mi and mi.mesh:
			var world_ab: AABB = mi.global_transform * mi.mesh.get_aabb()
			if first:
				combined = world_ab
				first = false
			else:
				combined = combined.merge(world_ab)
	return combined


func _build_decor() -> void:
	# Cozy island dressing: stone/wood paths, foliage, ambient animals, forest belt.
	var n := Node3D.new()
	n.set_script(load("res://scripts/town_decor.gd"))
	n.position = _layout_position("Decoration_Town", Vector3.ZERO)
	n.rotation_degrees.y = _layout_yaw("Decoration_Town", 0.0)
	n.set_meta(LAYOUT_PICK_META, "Decoration_Town")
	add_child(n)
	_decor = n


func _build_venues() -> void:
	# Each venue builds itself in world space; Khem walks straight in.
	_venue("res://scripts/venues/neon_club.gd", _layout_position("Venue_NeonClub", Vector3(-42, 0, -2)), _layout_yaw("Venue_NeonClub", 0.0))
	# Moved inland: at z=-4 the club's open-air lounge and greeters spilled onto
	# the beach sand. Its front now opens onto the east market street (z=-10).
	_venue("res://scripts/venues/banhad_club.gd", _layout_position("Venue_BanhadClub", Vector3(48, 0, -20)), _layout_yaw("Venue_BanhadClub", 0.0))
	_venue("res://scripts/venues/island_restaurant.gd", _layout_position("Venue_Restaurant", Vector3(-44, 0, -54)), _layout_yaw("Venue_Restaurant", 0.0))
	_venue("res://scripts/venues/music_shop.gd", _layout_position("Venue_MusicShop", Vector3(46, 0, -52)), _layout_yaw("Venue_MusicShop", 0.0))


func _venue(script_path: String, origin: Vector3, yaw: float = 0.0) -> void:
	if not ResourceLoader.exists(script_path):
		return
	var marker_name: String = {
		"res://scripts/venues/neon_club.gd": "Venue_NeonClub",
		"res://scripts/venues/banhad_club.gd": "Venue_BanhadClub",
		"res://scripts/venues/island_restaurant.gd": "Venue_Restaurant",
		"res://scripts/venues/music_shop.gd": "Venue_MusicShop",
	}.get(script_path, "")
	if Engine.is_editor_hint():
		var preview_models := {
			"res://scripts/venues/neon_club.gd": ["res://assets/environment/buildings/neon_club.glb", 6.4],
			"res://scripts/venues/banhad_club.gd": ["res://assets/environment/buildings/banhad_club.glb", 6.4],
			"res://scripts/venues/island_restaurant.gd": ["res://assets/environment/buildings/island_restaurant.glb", 7.0],
			"res://scripts/venues/music_shop.gd": ["res://assets/environment/buildings/music_shop.glb", 6.0],
		}
		var preview: Array = preview_models.get(script_path, [])
		if not preview.is_empty():
			_place(str(preview[0]), origin, yaw, float(preview[1]), false, marker_name)
		return
	var n := Node3D.new()
	n.set_script(load(script_path))
	n.position = origin
	n.rotation_degrees.y = yaw
	n.set_meta(LAYOUT_PICK_META, marker_name)
	add_child(n)
	# A soft map pin so the player can find each venue.
	n.add_to_group("map_marker")
	n.set_meta("map_color", Color(1.0, 0.5, 0.9))


func _build_density() -> void:
	# A proper residential quarter: homes line the east-west lane at z=-30
	# (Stardew-style — houses face the street, villagers stroll past them).
	var house := "res://assets/environment/buildings/town_house.glb"
	for i in HOUSES.size():
		var h: float = 4.2 + fmod(float(i) * 0.37, 0.9)   # subtle size variety
		var marker_name := "House_%02d" % (i + 1)
		_place(house, _layout_position(marker_name, HOUSES[i]), _layout_yaw(marker_name, HOUSE_YAWS[i]), h, true, marker_name)
	# Beach bar on the west shore — a lively spot between the pier and the club.
	_place("res://assets/environment/buildings/beach_bar.glb", _layout_position("Structure_BeachBar", Vector3(-19, 0, 2)), _layout_yaw("Structure_BeachBar", 12.0), 4.5, true, "Structure_BeachBar")


func _build_npcs() -> void:
	_npc({
		"char": "vendor_aunty", "name": "Aunty Som", "pos": _layout_position("NPC_AuntySom", Vector3(11, 0, -1)), "yaw": _layout_yaw("NPC_AuntySom", 180.0),
		"prompt": "Chat with Aunty Som", "id": "aunty",
		"lines": ["Sawatdee kha, Khem! Fresh mango from the morning market?",
			"The sea's been quiet lately. The fishermen say the catch keeps shrinking."],
		"friend": ["You're like family now, dear. Did you eat? You didn't eat."],
		"contact_title": "Market Vendor",
		"contact_line": "Come by the market, Khem! Fresh fruit always waiting for you.",
	})
	_npc({
		"char": "old_fisherman", "name": "Uncle Ravi", "pos": _layout_position("NPC_UncleRavi", Vector3(4.2, 0.05, 24)), "yaw": _layout_yaw("NPC_UncleRavi", 0.0),
		"prompt": "Chat with Uncle Ravi", "id": "fisher",
		"lines": ["Forty years I've fished this bay. These days I mostly look at it.",
			"The tide turns in an hour. You learn to feel it in your knees."],
		"friend": ["You've a good heart, lad. Sit a while. The sea does most of the talking anyway."],
		"contact_name": "Uncle Ravi", "contact_title": "Veteran Fisherman",
		"contact_line": "The fish know me, Khem. Call if you need to read the tides.",
	})
	_npc({
		"char": "tourist_girl", "name": "Mali", "pos": _layout_position("NPC_Mali", Vector3(-10, 0, -4)), "yaw": _layout_yaw("NPC_Mali", 120.0), "wander": true,
		"prompt": "Chat with Mali", "id": "tourist",
		"lines": ["This town is so pretty! I came to see the coral reefs.",
			"You're a marine biologist? So cool! Take lots of photos for me!"],
		"friend": ["The light at six in the morning! You have to see it. I haven't slept since Tuesday."],
		"contact_name": "Mali", "contact_title": "Visiting Photographer",
		"contact_line": "Got a gorgeous shot? I want to see every one!",
	})
	_npc({
		"char": "dive_shopkeeper", "name": "Chai", "pos": _layout_position("NPC_Chai", Vector3(-26, 0, -2.5)), "yaw": _layout_yaw("NPC_Chai", 150.0),
		"wander": true, "radius": 3.0, "speed": 1.0,
		"prompt": "Chat with Chai", "id": "diver",
		"lines": ["Welcome to the dive shop! Tanks, fins, masks, all tested.",
			"Check your air before you go down, and your buddy's air too. The reef is deeper than it looks."],
		"friend": ["Your tanks are always full here, friend. Slow breaths, slow kicks."],
		"contact_name": "Chai", "contact_title": "Dive Shop Owner",
		"contact_line": "Need gear or air? The shop's always open for you.",
	})
	_npc({
		"char": "bartender", "name": "Nong", "pos": _layout_position("NPC_Nong", Vector3(-37, 0, 1)), "yaw": _layout_yaw("NPC_Nong", 0.0),
		"prompt": "Chat with Nong", "id": "bartender",
		"lines": ["Welcome to my club, the loudest quiet place on the coast!",
			"Grab a drink, find the dance floor. Everybody passes through here sooner or later."],
		"friend": ["First round's on the house, friend. Second one too, if you dance."],
		"contact_name": "Nong", "contact_title": "Neon Club Owner",
		"contact_line": "The club's jumping tonight. Come and dance, the regulars miss you!",
	})
	_npc({
		"char": "boat_seller", "name": "Captain Decha", "pos": _layout_position("NPC_CaptainDecha", Vector3(25, 0, -4.5)), "yaw": _layout_yaw("NPC_CaptainDecha", 210.0),
		"prompt": "Chat with Captain Decha", "id": "boatman",
		"lines": ["Finest boats on the coast, built to last! Looking to upgrade?",
			"That jet ski of yours is solid. Rinse the salt off her and she'll treat you well."],
		"friend": ["For my friend, I'll tune your engine for free. She'll fly across the bay!"],
		"contact_name": "Captain Decha", "contact_title": "Boat Dealer",
		"contact_line": "Engine trouble? Call the Captain, I'll sort you out.",
	})
	_npc({
		"char": "food_vendor", "name": "Lung Kit", "pos": _layout_position("NPC_LungKit", Vector3(-42, 0, -57)), "yaw": _layout_yaw("NPC_LungKit", 0.0),
		"prompt": "Chat with Lung Kit", "id": "chef",
		"lines": ["Welcome to my island restaurant! Best seafood noodles in the province.",
			"Order at the counter. A hot meal gets you right back on your feet."],
		"friend": ["Family eats here any time! Sit where the breeze is."],
		"contact_name": "Lung Kit", "contact_title": "Island Restaurant Chef",
		"contact_line": "Hungry after a dive? I'll have a bowl ready for you.",
	})

	# --- Ambient townsfolk: strollers on street routes + beach wanderers.
	# They make Banhad Bay feel lived-in, Stardew-style — each walks a lane,
	# pauses, chats if you stop them, and never blocks a doorway.
	# NOTE: the lab coworkers (Sun/Wut/Taro) are STORY characters — their
	# models are never reused for villagers. Street life instead comes from
	# the town's own unique cast strolling their patches (below).
	# Beam busks by the plaza: sits playing real guitar sets, stands for breaks.
	if Engine.is_editor_hint():
		_place("res://assets/characters/street_musician/street_musician.glb",
			_layout_position("NPC_Beam", Vector3(-4.5, 0, -13)),
			_layout_yaw("NPC_Beam", 45.0), 1.8, false, "NPC_Beam")
	var beam := Node3D.new()
	beam.set_script(load("res://scripts/venues/busker.gd"))
	beam.display_name = "Beam"
	beam.npc_id = "beam"
	beam.face_yaw_deg = _layout_yaw("NPC_Beam", 45.0)
	beam.tint = Color(0.7, 0.85, 1.0)
	beam.music_path = "res://assets/audio/music/music_guitar_guitar_acoustic.mp3"
	beam.lines = PackedStringArray(["Every sunset here deserves its own song, friend.",
		"I write tunes about the sea. She has endless verses."])
	add_child(beam)
	beam.position = _layout_position("NPC_Beam", Vector3(-4.5, 0, -13))
	_mark(beam, Color(0.95, 0.95, 0.85))
	_npc({
		"char": "pirate_captain", "name": "Captain Preecha", "pos": _layout_position("NPC_CaptainPreecha", Vector3(-10, 0, 1.5)), "yaw": _layout_yaw("NPC_CaptainPreecha", 160.0),
		"wander": true, "radius": 5.0, "speed": 1.0,
		"prompt": "Chat with Captain Preecha", "id": "pirate",
		"lines": ["Arrr! These waters hide more stories than the tavern knows.",
			"The photo is free. The parrot is imaginary."],
	})
	# (Fah removed — she reused Mali's model and no tint could change only the
	# hair; one model = one character.)


func _npc(cfg: Dictionary) -> void:
	var char_name: String = cfg.get("char", "")
	var base := "res://assets/characters/%s/%s" % [char_name, char_name]
	if not ResourceLoader.exists(base + ".glb"):
		return
	var preview_markers := {
		"vendor_aunty": "NPC_AuntySom",
		"old_fisherman": "NPC_UncleRavi",
		"tourist_girl": "NPC_Mali",
		"dive_shopkeeper": "NPC_Chai",
		"bartender": "NPC_Nong",
		"boat_seller": "NPC_CaptainDecha",
		"food_vendor": "NPC_LungKit",
		"pirate_captain": "NPC_CaptainPreecha",
	}
	if Engine.is_editor_hint():
		_place(base + ".glb", cfg.get("pos", Vector3.ZERO), float(cfg.get("yaw", 180.0)),
			1.8, false, str(preview_markers.get(char_name, "NPC_" + char_name.to_pascal_case())))
		return
	var npc := Node3D.new()
	npc.set_script(load("res://scripts/npc.gd"))
	npc.position = cfg.get("pos", Vector3.ZERO)
	npc.display_name = cfg.get("name", char_name.capitalize())
	npc.model_path = base + ".glb"
	npc.anims_path = base + "_animations.tres"
	npc.prompt = cfg.get("prompt", "Talk")
	npc.face_yaw_deg = cfg.get("yaw", 180.0)
	npc.wander = cfg.get("wander", false)
	npc.wander_radius = cfg.get("radius", 4.0)
	npc.walk_speed = cfg.get("speed", 1.05)
	npc.tint = cfg.get("tint", Color.WHITE)
	npc.lines = PackedStringArray(cfg.get("lines", []))
	# Affinity / relationship
	npc.npc_id = cfg.get("id", "")
	npc.affinity_threshold = cfg.get("threshold", 3)
	npc.friend_lines = PackedStringArray(cfg.get("friend", []))
	npc.contact_name = cfg.get("contact_name", cfg.get("name", ""))
	npc.contact_title = cfg.get("contact_title", "")
	npc.contact_line = cfg.get("contact_line", "")
	add_child(npc)
	_mark(npc, Color(1.0, 0.7, 0.85) if npc.npc_id != "" else Color(0.95, 0.95, 0.85))


func _build_islets() -> void:
	for i in BayLand.islets.size():
		_make_islet(BayLand.islets[i], float(i) * 51.0, "Island_%02d" % (i + 1))


func _make_islet(islet: Vector3, seed_rot: float, marker_name: String) -> void:
	var center := Vector3(islet.x, 0.0, islet.y)
	var radius := islet.z
	# Palms ON the island top (no collision — backdrop, unreachable).
	var palm := "res://assets/environment/vegetation/palm_tree.glb"
	var n := 2
	for k in n:
		var ang := seed_rot + float(k) * 130.0
		var off := Vector3(cos(deg_to_rad(ang)), 0, sin(deg_to_rad(ang))) * (radius * 0.25)
		_place(palm, _on_the_floor(center + off), ang, 6.5, false, marker_name)


func _mark(n: Node3D, color: Color) -> void:
	n.add_to_group("map_marker")
	n.set_meta("map_color", color)


func _build_walls() -> void:
	var h := 6.0
	# Back and sides of the walkable town (land spans x[-65,65], z[-70, 8]).
	_wall(Vector3(0, h * 0.5, -70), Vector3(130, h, 1))
	_wall(Vector3(-65, h * 0.5, -31), Vector3(1, h, 78))
	_wall(Vector3(65, h * 0.5, -31), Vector3(1, h, 78))
	# The shoreline walls and pier guard rails are GONE: the beach and pier now
	# open straight into the sea — walk (or jump) in and Khem starts swimming.


func _wall(pos: Vector3, sz: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	body.global_position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	body.add_child(col)


## Editor-only stand-ins for nodes whose gameplay scripts intentionally do not
## execute under @tool.  They are generated without an owner, exactly like the
## rest of the preview, and therefore never get saved into the runtime scene.
func _build_runtime_preview_proxies() -> void:
	if not Engine.is_editor_hint():
		return
	_place("res://assets/characters/khem_hd/khem_hd.glb",
		_layout_position("Spawn_Player", Vector3(0, 0, -10)) + Vector3(0, 0.02, 0),
		_layout_yaw("Spawn_Player", 0.0), 1.8, false, "Spawn_Player")

	var boat_pos := _layout_position("Spawn_Boat", Vector3(3, 0, 36.2))
	_build_research_boat_preview(boat_pos, _layout_yaw("Spawn_Boat", 180.0))
	var crew := [
		["coworker_sun", "Preview_CrewSun", Vector3(-0.75, 0.35, 0.2)],
		["coworker_wut", "Preview_CrewWut", Vector3(0.75, 0.35, 0.2)],
		["coworker_taro", "Preview_CrewTaro", Vector3(0.0, 0.35, -0.9)],
	]
	var boat_basis := Basis(Vector3.UP, deg_to_rad(_layout_yaw("Spawn_Boat", 180.0)))
	for entry in crew:
		var character: String = entry[0]
		var crew_pos: Vector3 = boat_pos + boat_basis * (entry[2] as Vector3)
		_place("res://assets/characters/%s/%s.glb" % [character, character], crew_pos,
			_layout_yaw("Spawn_Boat", 180.0), 1.72, false, entry[1])

	# Venue cast members are also script-created at runtime.  Keeping these
	# proxies visible makes the editor population match the playable town.
	var venue_people := [
		["club_dancer_f", "Venue_NeonClub", Vector3(-3.0, 0, 0.5), "Preview_NeonDancer01", 15.0],
		["club_dancer_f", "Venue_NeonClub", Vector3(0.0, 0, -1.0), "Preview_NeonDancer02", -25.0],
		["club_dancer_f", "Venue_NeonClub", Vector3(3.0, 0, 1.0), "Preview_NeonDancer03", 20.0],
		["club_dancer_f", "Venue_BanhadClub", Vector3(-3.5, 0, 1.0), "Preview_BanhadDancer01", 20.0],
		["club_dancer_f", "Venue_BanhadClub", Vector3(0.0, 0, -1.5), "Preview_BanhadDancer02", -15.0],
		["club_dancer_f", "Venue_BanhadClub", Vector3(3.5, 0, 1.5), "Preview_BanhadDancer03", 30.0],
		["restaurant_cook", "Venue_Restaurant", Vector3(-3.0, 0, -2.0), "Preview_RestaurantCook", 180.0],
		["restaurant_waiter", "Venue_Restaurant", Vector3(3.0, 0, 3.0), "Preview_RestaurantWaiter", 200.0],
		["street_musician", "Venue_MusicShop", Vector3(0.0, 0, 1.0), "Preview_MusicShopMusician", 180.0],
	]
	for entry in venue_people:
		var venue_origin := _layout_position(entry[1], Vector3.ZERO)
		var venue_yaw := _layout_yaw(entry[1], 0.0)
		var venue_basis := Basis(Vector3.UP, deg_to_rad(venue_yaw))
		var person_pos: Vector3 = venue_origin + venue_basis * (entry[2] as Vector3)
		var person_marker: String = entry[3]
		var person_name: String = entry[0]
		_place("res://assets/characters/%s/%s.glb" % [person_name, person_name],
			_layout_position(person_marker, person_pos), _layout_yaw(person_marker, venue_yaw + float(entry[4])),
			1.75, false, person_marker)

	var fish_preview := [
		["fish_clownfish", "Underwater_FishClown", Vector3(-4, -4.5, 92), 0.45],
		["fish_butterflyfish", "Underwater_FishButterfly", Vector3(6, -5.0, 97), 0.52],
		["fish_bluetang", "Underwater_FishBlueTang", Vector3(-2, -6.0, 99), 0.5],
		["fish_angelfish", "Underwater_FishAngel", Vector3(8, -4.0, 91), 0.5],
		["fish_parrotfish", "Underwater_FishParrot", Vector3(-9, -5.3, 105), 0.7],
		["fish_seaturtle", "Underwater_SeaTurtle", Vector3(12, -5.8, 104), 1.35],
	]
	for entry in fish_preview:
		_place("res://assets/props/misc/%s.glb" % entry[0],
			_layout_position(entry[1], entry[2]), _layout_yaw(entry[1], 0.0),
			float(entry[3]), false, entry[1])
	_place("res://assets/environment/rocks/coral_cluster.glb",
		_layout_position("Underwater_DiveCoral01", Vector3(1, -8.0, 94)),
		_layout_yaw("Underwater_DiveCoral01", 30.0), 2.6, false, "Underwater_DiveCoral01")
	_place("res://assets/environment/rocks/coral_cluster.glb",
		_layout_position("Underwater_DiveCoral02", Vector3(7, -8.0, 98)),
		_layout_yaw("Underwater_DiveCoral02", 80.0), 2.2, false, "Underwater_DiveCoral02")
	_build_preview_dive_buoy()


## Match the editor preview to the runtime boat with the same CC0 cabin launch
## used at play time. No procedural hull is displayed in the harbor preview.
func _build_research_boat_preview(pos: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.name = "PreviewResearchVessel"
	root.set_meta(LAYOUT_PICK_META, "Spawn_Boat")
	root.position = Vector3(pos.x, WATER_Y - 0.11, pos.z)
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var visual := _attach_harbor_model(root, TEXTURED_RESEARCH_VESSEL, 2.05, Color(0.86, 0.94, 0.97))
	if visual == null:
		push_warning("Research launch asset missing")


func _build_preview_dive_buoy() -> void:
	var marker_name := "Dive_Buoy"
	var p := _layout_position(marker_name, Vector3(3, 0, 95))
	var root := Node3D.new()
	root.name = "PreviewDiveBuoy"
	root.position = Vector3(p.x, WATER_Y, p.z)
	root.set_meta(LAYOUT_PICK_META, marker_name)
	add_child(root)
	var hull := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.3
	cylinder.bottom_radius = 0.42
	cylinder.height = 1.0
	hull.mesh = cylinder
	var orange := StandardMaterial3D.new()
	orange.albedo_color = Color(1.0, 0.42, 0.08)
	orange.emission_enabled = true
	orange.emission = Color(0.7, 0.18, 0.02)
	hull.material_override = orange
	hull.position.y = 0.4
	root.add_child(hull)
	var beacon := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.17
	sphere.height = 0.34
	beacon.mesh = sphere
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.3, 1.0, 0.95)
	glow.emission_enabled = true
	glow.emission = Color(0.3, 1.0, 0.95)
	glow.emission_energy_multiplier = 3.0
	beacon.material_override = glow
	beacon.position.y = 1.15
	root.add_child(beacon)


func _spawn_player() -> void:
	var ps := load(PLAYER_SCENE) as PackedScene
	if ps == null:
		return
	_player = ps.instantiate()
	_player.mode = 0
	# Seamless bay: Khem walks into the sea to swim and climbs back out —
	# no invisible shore walls, no scene load.
	_player.amphibious = true
	_player.water_level = WATER_Y
	add_child(_player)
	# Safety: never spawn out over open water. Old dive/reef code could leave
	# hub_spawn parked far out on the pier (or past the shoreline); if the saved
	# point isn't clearly on the island or the near pier deck, drop Khem back on
	# solid ground in front of the pier.
	var default_spawn := _layout_position("Spawn_Player", Vector3(0, 0, -10))
	var sp: Vector3 = GameManager.hub_spawn
	if sp == Vector3(0, 0, -10):
		sp = default_spawn
	if sp.z > SHORE_Z:
		sp = default_spawn   # any point out over the water → back on the island
	_player.global_position = sp + Vector3(0, 0.4, 0)


func _spawn_companion() -> void:
	if not GameManager.has_companion() or not is_instance_valid(_player):
		return
	var f := DiveBuddy.new()
	f.target = _player
	f.swim = false
	add_child(f)
	f.global_position = _player.global_position + Vector3(1.4, 0.0, 1.4)


func _spawn_boat() -> void:
	var b := CharacterBody3D.new()
	b.set_script(load("res://scripts/boat.gd"))
	add_child(b)
	b.rest_y = WATER_Y - 0.12   # hull sits IN the water, not hovering above it
	# Docked at the pier's seaward end. The hull is 5.4 m long, so the origin
	# sits far enough out that the STERN clears the deck end (z=33) instead of
	# riding up onto the planks — but still within reach to board (E) from the
	# pier tip.
	var boat_spawn := _layout_position("Spawn_Boat", Vector3(3, 0, 36.2))
	b.global_position = Vector3(boat_spawn.x, b.rest_y, boat_spawn.z)
	b.lie(deg_to_rad(_layout_yaw("Spawn_Boat", 180.0)))   # bow out to sea, stern to the pier
	b.player_ref = _player
	var boat_dock := _layout_position("Spawn_BoatDock", Vector3(3, 0.3, 31.5))
	b.dock_pos = boat_dock   # where Khem steps back onto the pier
	b.home_pos = Vector3(boat_spawn.x, 0, boat_spawn.z)
	b.bounds_center = Vector3(0, 0, 70)
	b.bounds_radius = 150.0
	_boat = b


## The old dive spots teleported into a separate reef scene — REMOVED. This
## bay IS the dive site (open world): once Dr. Sorn hands out the mission, a
## glowing buoy marks the fish-rich patch. Drive the boat there (or swim),
## anchor, and free-dive on the spot — no scene load, no forced gear prompt.
func _spawn_dive_spots() -> void:
	var c := _layout_position("Dive_Buoy", Vector3(3, 0, 95))
	var buoy := Moored.tie(self, "DiveBuoy", Vector3(c.x, WATER_Y, c.z), 0.0, 1.1, 1.1, 0.7, 1.4)
	buoy.add_box(Vector3.UP * 0.4, Vector3(0.7, 1.3, 0.7))
	buoy.add_to_group("map_marker")
	buoy.set_meta("map_color", Color(0.3, 1.0, 0.95))

	var hull := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.3
	cyl.bottom_radius = 0.42
	cyl.height = 1.0
	hull.mesh = cyl
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(1.0, 0.45, 0.1)
	omat.emission_enabled = true
	omat.emission = Color(1.0, 0.4, 0.1)
	omat.emission_energy_multiplier = 0.7
	hull.material_override = omat
	hull.position.y = 0.4
	buoy.add_child(hull)

	var beacon := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	beacon.mesh = sph
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.4, 1.0, 0.95)
	bmat.emission_enabled = true
	bmat.emission = Color(0.3, 1.0, 0.95)
	bmat.emission_energy_multiplier = 3.0
	beacon.material_override = bmat
	beacon.position.y = 1.15
	buoy.add_child(beacon)

	var light := OmniLight3D.new()
	light.light_color = Color(0.35, 1.0, 0.95)
	light.light_energy = 1.6
	light.omni_range = 11.0
	light.shadow_enabled = false
	light.position.y = 1.2
	buoy.add_child(light)

	# The reef patch under the buoy — a dense photographable cluster.
	var buoy_fish := [
		["clownfish", Vector3(-4, -4.5, 92)], ["butterflyfish", Vector3(6, -5.0, 97)],
		["bluetang", Vector3(-2, -6.0, 99)], ["angelfish", Vector3(8, -4.0, 91)],
	]
	for f in buoy_fish:
		var fish := Node3D.new()
		fish.set_script(load("res://scripts/fish.gd"))
		fish.species_id = f[0]
		fish.position = f[1]
		add_child(fish)
	_place("res://assets/environment/rocks/coral_cluster.glb", _on_the_floor(Vector3(1, 0, 94)), 30.0, 2.6, false)
	_place("res://assets/environment/rocks/coral_cluster.glb", _on_the_floor(Vector3(7, 0, 98)), 80.0, 2.2, false)


func _spawn_hud() -> void:
	var hs := load(HUD_SCENE) as PackedScene
	if hs == null:
		return
	_hud = hs.instantiate()
	add_child(_hud)
	if _hud.has_method("bind_player"):
		_hud.bind_player(_player)
	if is_instance_valid(_boat):
		_boat.hud_ref = _hud


# --- The story in this world ------------------------------------------------

const WRECK_AT := Vector3(24.0, WATER_Y, 128.0)
const PIER_AREA := Rect2(0.8, 12.0, 4.4, 22.0)

var _pontoons := {}
var _net_light: SeaSparkle
var _bay_light: SeaSparkle
var _wreck_marker: Node3D
var _finale_started := false


## Where the story puts things in this world.
func story_places() -> Dictionary:
	var places := {
		"twine": _on_the_floor(Vector3(3.6, 0.0, 91.4)) + Vector3.UP * 0.02,
		"sample": Vector3(4.25, 0.03, 31.6),
		"lantern": Vector3(1.72, 0.03, 30.2),
		"jetski": _boat.global_position + Vector3.UP * 2.1,
		"buoy": _layout_position("Dive_Buoy", Vector3(3, 0, 95)) + Vector3.UP * 2.6,
		"glow": WRECK_AT,
		"to_interior": _layout_position("ResearchCenter", Vector3(0, 0, -47)) + Vector3(0, 3.6, 9.4),
		"to_reef": WRECK_AT + Vector3.UP * 3.2,
		"basket_1": Vector3(7.3, 0.06, 21.6), "basket_2": Vector3(7.9, 0.06, 27.4),
		"basket_3": Vector3(-2.4, 0.06, 30.2),
	}
	var on_ground := {
		"litter_1": Vector2(-33.0, 5.2), "litter_2": Vector2(-14.5, 6.4), "litter_3": Vector2(-3.5, 5.4),
		"litter_4": Vector2(9.0, 6.6), "litter_5": Vector2(19.5, 5.0), "litter_6": Vector2(38.0, 6.2),
		"crate_1": Vector2(12.5, 30.0), "crate_2": Vector2(-9.0, 36.5), "crate_3": Vector2(8.5, 43.0),
		"tank_1": Vector2(-15.6, 3.6), "tank_2": Vector2(26.8, 3.8),
	}
	for place: String in on_ground:
		var flat: Vector2 = on_ground[place]
		var at := Vector3(flat.x, 0.0, flat.y)
		places[place] = Vector3(at.x, get_island_ground_y(at), at.z)
	return places


## What a thing of the story lies on, if that moves.
func story_ground(place: String) -> Node3D:
	return _pontoons[{"basket_1": "HarborDockEast", "basket_2": "HarborDockEast", "basket_3": "HarborDockWest"}[place]] \
		if place.begins_with("basket") else null


func on_the_pier(at: Vector3) -> bool:
	return PIER_AREA.has_point(Vector2(at.x, at.z)) and at.y > -0.5


## Brings the bay in line with the story. Runs again whenever the story moves.
func _follow_story() -> void:
	if _net_light == null:
		_net_light = SeaSparkle.create(Vector2(46.0, 34.0), true)
		_net_light.position = WRECK_AT + Vector3.UP * 0.12
		add_child(_net_light)
		var subject := PhotoSubject.create("glow")
		subject.position = WRECK_AT
		add_child(subject)
	_net_light.full_strength = 0.0 if Story.past("lift") else 1.0
	if Story.past("chart") and _wreck_marker == null:
		_wreck_marker = Node3D.new()
		_wreck_marker.set_script(load("res://scripts/dive_spot.gd"))
		_wreck_marker.target_scene = GameManager.SCENE_REEF
		_wreck_marker.hub_spawn_override = GameManager.PIER
		_wreck_marker.marker_color = Color(1.0, 0.80, 0.25)
		_wreck_marker.position = WRECK_AT
		add_child(_wreck_marker)
	if Story.at("finale") and not _finale_started:
		_finale_started = true
		Finale.play_in(self, _hud, _player)


## The last evening: the plankton lights up the whole bay.
func light_up_the_bay(on: bool) -> void:
	if on:
		_bay_light = SeaSparkle.create(Vector2(150.0, 110.0), false)
		_bay_light.position = Vector3(3.0, WATER_Y + 0.14, 62.0)
		add_child(_bay_light)
	elif _bay_light:
		_bay_light.queue_free()
		_bay_light = null


func _on_child_exiting_tree(_node: Node) -> void:
	pass # Replace with function body.


func _on_child_entered_tree(node: Node) -> void:
	pass # Replace with function body.


func _on_visibility_changed() -> void:
	pass # Replace with function body.
