extends Node3D

## Inside the Banhad Bay Marine Research Center — a large, professional marine
## facility laid out as three connected spaces:
##   • Main lab (open) — coworker desks along the west wall, the showpiece
##     aquarium and lab tanks on the north wall, gear and the exit to the south.
##   • Meeting area (open-plan, north-east) — a conference table where the team
##     gathers for stand-ups.
##   • Dr. Sorn's private boss office (south-east) and Khem's dorm nook
##     (south-west), each a partitioned room with a doorway.
##
## Room: 28 m (x) × 22 m (z), ceiling at y = 4.0 m, floor top at y = 0.
## The inhabitants (Dr. Sorn, Sun, Wut, Taro) run a small ambient routine so the
## centre feels alive — they sit and work, stroll the floor, and gather for
## meetings on a timer.

const PLAYER_SCENE := "res://scenes/player.tscn"
const HUD_SCENE := "res://scenes/ui/hud.tscn"

const WALL_COLOR  := Color(0.95, 0.95, 0.96)
const ACCENT_COLOR := Color(0.16, 0.46, 0.56)
const FLOOR_COLOR := Color(0.74, 0.77, 0.8)
const CEIL_COLOR  := Color(0.9, 0.92, 0.94)
const NOOK_COLOR  := Color(0.2,  0.55, 0.6)

const HALF_W : float = 14.0
const HALF_D : float = 11.0
const CEIL_H : float = 4.0

# Desk row (against the west wall). Chair/seat is tucked 1.1 m to the east (room
# side) so the worker sits AT the desk, facing it — not floating in the room.
const DESK_X : float = -13.0
const SEAT_X : float = -11.9

var _hud: Node = null
var _player: CharacterBody3D
var _meeting_active: bool = false
var _chairs := {}
var _speaker := 0


func _ready() -> void:
	_setup_environment()
	_build_shell()
	_build_offices()
	_furnish_lab()
	_build_meeting()
	_place_people()
	_spawn_player()
	_spawn_companion()
	_spawn_hud()
	_start_meeting_timer()
	GroundNav.survey(self, Rect2(-14.0, -11.0, 28.0, 22.0), 0.35)

	StoryStage.open(self, "interior")
	AudioManager.play_music_path(GameManager.MUSIC_EXPLORE, -12.0, 1.0)
	AudioManager.stop_ambient()


# ---------------------------------------------------------------------------
# Environment — bright, clean marine-lab lighting
# ---------------------------------------------------------------------------
func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.12, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.92, 0.98)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var light_positions: Array[Vector3] = [
		Vector3(-8.0, 3.8, -5.0), Vector3(0.0, 3.8, -5.0), Vector3(-6.0, 3.8, 4.0),
		Vector3(9.0, 3.8, -6.0), Vector3(10.0, 3.8, 7.0), Vector3(-11.0, 3.8, 7.0),
	]
	for lp: Vector3 in light_positions:
		var l := OmniLight3D.new()
		l.position = lp
		l.light_color = Color(0.96, 0.97, 1.0)
		l.light_energy = 1.7
		l.omni_range = 16.0
		l.shadow_enabled = false
		add_child(l)


# ---------------------------------------------------------------------------
# Box helpers
# ---------------------------------------------------------------------------
func _wall(center: Vector3, sz: Vector3, color: Color = WALL_COLOR) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	body.position = center
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mi.material_override = mat
	body.add_child(mi)


func _slab(center: Vector3, sz: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mi.material_override = mat
	mi.position = center
	add_child(mi)


func _glass(center: Vector3, sz: Vector3) -> void:
	# Decorative low divider — transparent, no collision, kept clear of NPC paths.
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.8, 0.9, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.05
	mat.metallic = 0.3
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_shell() -> void:
	# Floor MUST be a solid StaticBody (a plain mesh has no collision → the
	# player falls through into the void the instant the scene loads).
	_wall(Vector3(0, -0.25, 0), Vector3(28.8, 0.5, 22.8), FLOOR_COLOR)    # floor (solid)
	_wall(Vector3(0, 4.2, 0), Vector3(28.8, 0.4, 22.8), CEIL_COLOR)       # ceiling
	# Outer walls
	_wall(Vector3(0, 2.0, -11.2), Vector3(28.8, 4.0, 0.4))   # north
	_wall(Vector3(0, 2.0,  11.2), Vector3(28.8, 4.0, 0.4))   # south (solid; exit is a portal)
	_wall(Vector3( 14.2, 2.0, 0), Vector3(0.4, 4.0, 22.8))   # east
	_wall(Vector3(-14.2, 2.0, 0), Vector3(0.4, 4.0, 22.8))   # west
	# A teal baseboard accent stripe along the north wall.
	_slab(Vector3(0, 0.25, -10.95), Vector3(28.0, 0.5, 0.06), ACCENT_COLOR)


# ---------------------------------------------------------------------------
# Private rooms — Dr. Sorn's boss office (SE) and Khem's dorm nook (SW)
# ---------------------------------------------------------------------------
func _build_offices() -> void:
	# ---- Dr. Sorn's boss office (south-east corner) ----
	# North partition (solid) and west partition (with a doorway gap z 6.5..8.3).
	_wall(Vector3(10.0, 2.0, 4.0), Vector3(8.0, 4.0, 0.3))
	_wall(Vector3(6.0, 2.0, 5.25), Vector3(0.3, 4.0, 2.5))
	_wall(Vector3(6.0, 2.0, 9.65), Vector3(0.3, 4.0, 2.7))
	_slab(Vector3(10.2, 0.02, 7.6), Vector3(7.0, 0.04, 5.6), Color(0.3, 0.34, 0.4))   # office rug

	# ---- Khem's dorm nook (south-west corner) ----
	_wall(Vector3(-11.5, 2.0, 5.0), Vector3(5.0, 4.0, 0.3))
	_wall(Vector3(-9.0, 2.0, 6.0), Vector3(0.3, 4.0, 2.0))
	_wall(Vector3(-9.0, 2.0, 9.9), Vector3(0.3, 4.0, 2.2))
	_slab(Vector3(-11.5, 0.021, 8.3), Vector3(4.4, 0.04, 4.6), NOOK_COLOR)


# ---------------------------------------------------------------------------
# Prop placement
# ---------------------------------------------------------------------------
func _place(model_path: String, pos: Vector3, rot_y_deg: float, height_m: float, center: bool = false, solid: bool = true) -> void:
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
	if center:
		# Furniture GLBs often have an off-center origin — recentre so the
		# visual sits EXACTLY where placed (chairs line up with sitters).
		ModelUtils.center_model_xz(inst)
	if solid:
		Solid.stand(inst)
	var meshes: Array[Node] = inst.find_children("*", "MeshInstance3D", true)
	if meshes.size() > 0:
		var fm := meshes[0] as MeshInstance3D
		if fm != null and not ModelUtils.has_vertex_normals(fm):
			ModelUtils.generate_normals_for_all(inst)


## A desk + chair pair against the west wall: desk faces east into the room,
## chair pulled out on the room side. Whoever uses it sits AT the chair (SEAT_X),
## never inside the desk. Chair models front is -Z, so +90° turns them WEST to
## face the desk (the old -90° left every chair facing away from its desk).
func _desk(z: float) -> void:
	# Desk front is -Z (same convention as the chairs): -90° turns it EAST to
	# face into the room/its chair — at +90° every desk faced the wall.
	_place("res://assets/props/furniture/research_desk.glb", Vector3(DESK_X, 0.0, z), -90.0, 1.05, true)
	_chairs[z] = RollingChair.place(self, Vector3(SEAT_X, 0.0, z), 90.0)


## A potted plant assembled from a pot cylinder + tropical bush — greenery that
## makes the lab read as a lived-in workplace.
func _plant(pos: Vector3) -> void:
	var pot := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.3
	cyl.bottom_radius = 0.24
	cyl.height = 0.38
	pot.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.4, 0.3)
	mat.roughness = 0.9
	pot.material_override = mat
	pot.position = pos + Vector3(0, 0.19, 0)
	add_child(pot)
	_place("res://assets/environment/vegetation/bush_tropical.glb", pos + Vector3(0, 0.34, 0), float(int(pos.x * 31.0)), 0.85, false, false)
	Solid.post(self, pos, 0.3, 0.38)


func _furnish_lab() -> void:
	# Showpiece aquarium + lab tank on the north wall.
	_place("res://assets/props/decorations/aquarium_large.glb", Vector3(-3.0, 0.0, -10.4), 0.0, 1.8, true)
	_place("res://assets/props/decorations/lab_tank.glb", Vector3(1.5, 0.0, -10.4), 0.0, 1.3, true)
	_place("res://assets/props/decorations/whiteboard.glb", Vector3(-8.0, 0.0, -10.6), 180.0, 1.8, true)
	# The east half of the north wall was a blank expanse — dress it.
	_place("res://assets/props/furniture/bookshelf.glb", Vector3(4.8, 0.0, -10.5), 0.0, 2.0, true)
	_place("res://assets/props/decorations/lab_tank.glb", Vector3(12.8, 0.0, -10.4), 0.0, 1.3, true)
	# Indoor greenery — clear of the desk row (a plant behind the first desk
	# looked like an object floating over it).
	_plant(Vector3(-13.2, 0.0, 2.2))
	_plant(Vector3(13.2, 0.0, -10.2))
	_plant(Vector3(3.6, 0.0, 10.2))
	_plant(Vector3(-6.8, 0.0, 10.2))

	# Coworker desk row (west wall). Khem's own desk + the three coworkers.
	_desk(-9.0)   # Khem's desk
	_desk(-5.0)     # Sun
	_desk(-1.0)   # Wut
	_desk( 3.0)     # Taro

	# Gear staged near the south entrance.
	_place("res://assets/props/items/oxygen_tank.glb", Vector3(-4.5, 0.0, 9.0), 20.0, 0.9)
	_place("res://assets/props/items/oxygen_tank.glb", Vector3(-3.6, 0.0, 9.4), -15.0, 0.9)
	_place("res://assets/props/containers/fruit_crate.glb", Vector3(-5.6, 0.0, 8.4), 10.0, 0.55)

	# Dr. Sorn's office furniture (chair faces his desk east; desk faces WEST
	# back at the chair — not the wall behind it).
	_place("res://assets/props/furniture/research_desk.glb", Vector3(12.8, 0.0, 8.0), 90.0, 1.1, true)
	_chairs["sorn"] = RollingChair.place(self, Vector3(11.7, 0.0, 8.0), -90.0)
	_place("res://assets/props/furniture/bookshelf.glb", Vector3(8.0, 0.0, 10.6), 180.0, 2.0, true)
	_place("res://assets/props/furniture/bookshelf.glb", Vector3(11.0, 0.0, 10.6), 180.0, 2.0, true)

	# Dorm: bed + sleep trigger.
	_place("res://assets/props/furniture/single_bed.glb", Vector3(-11.5, 0.0, 8.6), 0.0, 0.9, true)
	var bed := Node3D.new()
	bed.set_script(load("res://scripts/bed.gd"))
	bed.position = Vector3(-11.5, 0.0, 8.6)
	bed.model_path = ""
	add_child(bed)
	_mark(bed, Color(1.0, 0.8, 0.4))

	# Exit — a VISIBLE glass double door set into the south wall, with a teal
	# frame, an EXIT sign and a doormat, so players always know the way out.
	var frame := Color(0.13, 0.45, 0.55)
	_slab(Vector3(-1.35, 1.3, 10.98), Vector3(0.2, 2.6, 0.25), frame)
	_slab(Vector3(1.35, 1.3, 10.98), Vector3(0.2, 2.6, 0.25), frame)
	_slab(Vector3(0.0, 2.65, 10.98), Vector3(2.9, 0.2, 0.25), frame)
	_glass(Vector3(-0.65, 1.25, 10.95), Vector3(1.18, 2.4, 0.08))
	_glass(Vector3(0.65, 1.25, 10.95), Vector3(1.18, 2.4, 0.08))
	_slab(Vector3(0.0, 0.02, 9.6), Vector3(2.6, 0.04, 1.4), Color(0.45, 0.32, 0.22))   # doormat
	var exit_sign := Label3D.new()
	exit_sign.text = "EXIT"
	exit_sign.font_size = 72
	exit_sign.modulate = Color(0.35, 1.0, 0.55)
	exit_sign.outline_size = 14
	exit_sign.pixel_size = 0.005
	exit_sign.position = Vector3(0.0, 3.0, 10.7)
	add_child(exit_sign)

	var door := Node3D.new()
	door.set_script(load("res://scripts/portal.gd"))
	door.position = Vector3(0.0, 0.0, 10.0)
	door.prompt = "Leave — back to town"
	door.target_scene = GameManager.SCENE_HUB
	door.set_spawn = true
	door.hub_spawn_override = Vector3(0, 0, -16)
	add_child(door)
	_mark(door, Color(0.4, 1.0, 0.6))


# ---------------------------------------------------------------------------
# Open-plan meeting area (north-east). Conference table the team gathers around.
# ---------------------------------------------------------------------------
func _build_meeting() -> void:
	_slab(Vector3(8.5, 0.02, -7.0), Vector3(8.0, 0.04, 6.0), Color(0.28, 0.42, 0.46))   # rug
	# Glass divider behind the table (against the north wall — never on a walk path).
	_glass(Vector3(8.5, 1.1, -10.0), Vector3(7.5, 2.2, 0.12))

	var table := "res://assets/props/furniture/conference_table.glb"
	_place(table, Vector3(8.5, 0.0, -7.0), 0.0, 1.05, true)
	# Chairs around the table, every seat turned to FACE the table
	# (chair model front is -Z).
	_chairs["sun_table"] = RollingChair.place(self, Vector3(6.4, 0.0, -7.0), -90.0)
	_chairs["wut_table"] = RollingChair.place(self, Vector3(8.5, 0.0, -5.2), 0.0)
	_chairs["taro_table"] = RollingChair.place(self, Vector3(10.6, 0.0, -7.0), 90.0)
	RollingChair.place(self, Vector3(8.5, 0.0, -8.8), 180.0)


# ---------------------------------------------------------------------------
# People — Dr. Sorn (boss office, alone) + Sun / Wut / Taro (lab desks)
# ---------------------------------------------------------------------------
func _place_people() -> void:
	# --- Dr. Sorn: the boss, in his private office, ALONE. ---
	var sorn := _make_npc({
		"kind": "sorn", "char": "dr_sorn", "name": "Dr. Sorn",
		"desk": _chairs["sorn"], "prompt": "Talk to Dr. Sorn",
		"station": Vector3(9.5, 0.0, 9.5), "station_yaw": 180.0,
	})
	if sorn:
		sorn.lines = PackedStringArray([
			"The dorm across the lab is yours. Sleep there when you want a fresh day.",
			"Bring me numbers, Khem. Numbers and photos.",
		])

	# Each coworker alternates between the desk and a job of their own.
	_make_npc({
		"kind": "companion", "id": "sun", "char": "coworker_sun", "name": "Sun",
		"desk": _chairs[-5.0], "table": _chairs["sun_table"],
		"station": Vector3(-3.0, 0.0, -9.1), "station_yaw": 0.0,
	})
	_make_npc({
		"kind": "companion", "id": "wut", "char": "coworker_wut", "name": "Wut",
		"desk": _chairs[-1.0], "table": _chairs["wut_table"],
		"station": Vector3(-4.0, 0.0, 8.0), "station_yaw": 180.0,
	})
	_make_npc({
		"kind": "companion", "id": "taro", "char": "coworker_taro", "name": "Taro",
		"desk": _chairs[3.0], "table": _chairs["taro_table"],
		"station": Vector3(1.5, 0.0, -9.3), "station_yaw": 0.0,
	})


func _make_npc(cfg: Dictionary) -> Node3D:
	var ch: String = cfg.get("char", "")
	var base := "res://assets/characters/%s/%s" % [ch, ch]
	if not ResourceLoader.exists(base + ".glb"):
		return null
	var n := Node3D.new()
	n.set_script(load("res://scripts/lab_npc.gd"))
	n.npc_kind = cfg.get("kind", "companion")
	n.companion_id = cfg.get("id", "")
	n.display_name = cfg.get("name", "Coworker")
	n.model_path = base + ".glb"
	n.anims_path = base + "_animations.tres"
	n.prompt = cfg.get("prompt", "Talk")
	n.desk = cfg["desk"]
	n.table = cfg.get("table")
	n.station = cfg["station"]
	n.station_yaw_deg = cfg["station_yaw"]
	add_child(n)
	return n


# ---------------------------------------------------------------------------
# Stand-ups at the table: the team gathers, speaks in turn, and goes back.
# ---------------------------------------------------------------------------
func _start_meeting_timer() -> void:
	while is_inside_tree():
		await get_tree().create_timer(75.0).timeout
		_set_meeting(true)
		for turn in 9:
			await get_tree().create_timer(5.0).timeout
			_pass_the_word()
		_set_meeting(false)


func _set_meeting(on: bool) -> void:
	_meeting_active = on
	get_tree().call_group("lab_npc", "set_meeting", on)


func _pass_the_word() -> void:
	var team := get_tree().get_nodes_in_group("lab_npc").filter(func(n: Node) -> bool: return n.table != null and n.visible)
	_speaker += 1
	for i in team.size():
		team[i].set_speaking(i == _speaker % team.size())


# ---------------------------------------------------------------------------
func _mark(n: Node3D, color: Color) -> void:
	n.add_to_group("map_marker")
	n.set_meta("map_color", color)


func _spawn_player() -> void:
	var ps := load(PLAYER_SCENE) as PackedScene
	if ps == null:
		return
	var p := ps.instantiate()
	p.mode = 0
	add_child(p)
	p.global_position = Vector3(0.0, 0.05, 8.5)
	_player = p


func _spawn_companion() -> void:
	if GameManager.has_companion():
		bring_companion(_player.global_transform.translated(Vector3(1.4, 0.0, 1.2)))


## The buddy starts following from where he or she stands.
func bring_companion(at: Transform3D) -> void:
	if get_tree().get_first_node_in_group("companion_follower"):
		return
	var f := DiveBuddy.new()
	f.target = _player
	add_child(f)
	f.global_transform = at


func _spawn_hud() -> void:
	var hs := load(HUD_SCENE) as PackedScene
	if hs == null:
		return
	_hud = hs.instantiate()
	add_child(_hud)
	var p: Node = get_tree().get_first_node_in_group("player")
	if _hud.has_method("bind_player"):
		_hud.bind_player(p)


## Where the story puts things in this room.
func story_places() -> Dictionary:
	return {
		"microscope": Vector3(DESK_X + 0.35, 0.78, -9.35),
		"to_hub": Vector3(0.0, 2.3, 10.0),
		"to_reef": Vector3(0.0, 2.3, 10.0),
	}
