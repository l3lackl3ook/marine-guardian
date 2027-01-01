@tool
extends Node3D

## Cozy-island dressing for Banhad Bay. Everything here is decorative and placed
## ONLY on solid land (never over the water) via a strict land-bounds guard.
##
##   • A tidy, deliberate STONE path network (no crossings, never into the sea).
##   • Diverse Thai flora — coconut palms, banana trees and golden Ratchaphruek
##     — distributed for shade inside and around the town.
##   • Dreamy flower beds (lavender + tropical blooms) and dense grass framing
##     the houses and paths.
##   • A few ambient animals for life.

const STONE_TEX := "res://assets/textures/thai_town/thai_coastal_path.png"
const PLAZA_TEX := "res://assets/textures/thai_town/thai_plaza_tile.png"
const GRASS_TEX := "res://assets/textures/nature/town_grass.png"
const PICK_META := &"map_layout_marker"

const PALM := "res://assets/environment/vegetation/coconut_palm_tree.glb"
const BANANA := "res://assets/environment/vegetation/banana_tree.glb"
const RATCHA := "res://assets/environment/vegetation/ratchaphruek_tree.glb"
const OLD_PALM := "res://assets/environment/vegetation/palm_tree.glb"

const LAVENDER := "res://assets/environment/vegetation/lavender_patch.glb"
const TROPICAL := "res://assets/environment/vegetation/tropical_flower_patch.glb"
const BUSH := "res://assets/environment/vegetation/bush_tropical.glb"
const FERN := "res://assets/environment/vegetation/fern_cluster.glb"
const GRASS := "res://assets/environment/vegetation/grass_tuft.glb"

const CAT := "res://assets/props/misc/stray_cat.glb"
const DOG := "res://assets/props/misc/island_dog.glb"
const BIRD := "res://assets/props/misc/seagull_bird.glb"

const TRUNK_RADIUS := {PALM: 0.2, OLD_PALM: 0.2, BANANA: 0.22, RATCHA: 0.42}

# Land footprint: x in [-65, 65], top at y=0, dry land z <= ~6 (water beyond).
const LAND_HALF_X := 64.0
const LAND_FRONT_Z := 3.8     # flat land ends here — the beach RAMP starts at 4
const LAND_BACK_Z := -69.0

var _stone_mat: StandardMaterial3D
var _plaza_mat: StandardMaterial3D

# Every path segment [from, to, width] — filled by _build_paths and used to
# reject any tree/flower/lamp that would land on (or lean over) a walkway.
var _path_segs: Array = []
var _pads: Array[Rect2] = []
var _path_serial := 0
var _pad_serial := 0
var _tree_serial := 0
var _flora_serial := 0
var _lawn_serial := 0
var _lamp_serial := 0
var _bench_serial := 0
var _animal_serial := 0


func _decor_position(marker_name: String, fallback: Vector3) -> Vector3:
	var world := get_parent() as Node3D
	if world and world.has_method("_layout_position"):
		return to_local(world.call("_layout_position", marker_name, to_global(fallback)))
	return fallback


func _decor_yaw(marker_name: String, fallback: float) -> float:
	var world := get_parent() as Node3D
	if world and world.has_method("_layout_yaw"):
		return float(world.call("_layout_yaw", marker_name, fallback + global_rotation_degrees.y)) \
			- global_rotation_degrees.y
	return fallback


func _tag(node: Node, marker_name: String) -> void:
	node.set_meta(PICK_META, marker_name)


func _ready() -> void:
	_path_serial = 0
	_pad_serial = 0
	_tree_serial = 0
	_flora_serial = 0
	_lawn_serial = 0
	_lamp_serial = 0
	_bench_serial = 0
	_animal_serial = 0
	_init_materials()
	_build_paths()
	_build_square()
	_lay_lawns()
	_plant_trees()
	_scatter_flora()
	_place_lamps()
	_spawn_animals()


# ---------------------------------------------------------------------------
# Town square — a paved court with a fountain just off the avenue, filling the
# bare stretch between the market street and the residential lane.
# ---------------------------------------------------------------------------
func _build_square() -> void:
	var fountain_marker := "Decor_Fountain"
	var c := _decor_position(fountain_marker, Vector3(-9, 0, -20))
	_pad(c, 7.0)
	# Fountain: stone basin, glowing water disc, centre column.
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.6, 0.58, 0.52)
	stone.roughness = 0.95
	var basin := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 1.7
	bc.bottom_radius = 1.85
	bc.height = 0.55
	basin.mesh = bc
	basin.material_override = stone
	basin.position = c + Vector3(0, 0.28, 0)
	_tag(basin, fountain_marker)
	add_child(basin)
	var water := MeshInstance3D.new()
	var wc := CylinderMesh.new()
	wc.top_radius = 1.5
	wc.bottom_radius = 1.5
	wc.height = 0.08
	water.mesh = wc
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.4, 0.75, 0.85)
	wmat.emission_enabled = true
	wmat.emission = Color(0.3, 0.6, 0.7)
	wmat.emission_energy_multiplier = 0.5
	wmat.roughness = 0.1
	water.material_override = wmat
	# ABOVE the solid basin rim — at 0.5 it was buried inside the stone
	# cylinder and the fountain looked like a dry grey disc.
	water.position = c + Vector3(0, 0.58, 0)
	_tag(water, fountain_marker)
	add_child(water)

	# The actual fountain: a particle jet arcing from the top bowl into the pool.
	var jet := GPUParticles3D.new()
	jet.amount = 56
	jet.lifetime = 1.1
	jet.preprocess = 1.0
	var jm := ParticleProcessMaterial.new()
	jm.direction = Vector3(0, 1, 0)
	jm.spread = 14.0
	jm.initial_velocity_min = 2.4
	jm.initial_velocity_max = 3.2
	jm.gravity = Vector3(0, -8.5, 0)
	jm.scale_min = 0.6
	jm.scale_max = 1.0
	jet.process_material = jm
	var drop := SphereMesh.new()
	drop.radius = 0.05
	drop.height = 0.1
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.75, 0.92, 1.0)
	dmat.emission_enabled = true
	dmat.emission = Color(0.55, 0.8, 0.95)
	dmat.emission_energy_multiplier = 1.4
	dmat.roughness = 0.05
	drop.material = dmat
	jet.draw_pass_1 = drop
	_tag(jet, fountain_marker)
	add_child(jet)
	jet.position = c + Vector3(0, 1.68, 0)
	var column := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.18
	cc.bottom_radius = 0.28
	cc.height = 1.2
	column.mesh = cc
	column.material_override = stone
	column.position = c + Vector3(0, 0.9, 0)
	_tag(column, fountain_marker)
	add_child(column)
	var bowl := MeshInstance3D.new()
	var bo := CylinderMesh.new()
	bo.top_radius = 0.6
	bo.bottom_radius = 0.45
	bo.height = 0.18
	bowl.mesh = bo
	bowl.material_override = stone
	bowl.position = c + Vector3(0, 1.55, 0)
	_tag(bowl, fountain_marker)
	add_child(bowl)
	# One solid collider for the whole fountain.
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_tag(body, fountain_marker)
	add_child(body)
	body.position = c
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 1.95
	cs.height = 1.8
	col.shape = cs
	col.position.y = 0.9
	body.add_child(col)
	# Elegant sittable benches facing the fountain (E to sit and rest).
	_bench(c + Vector3(-3.4, 0, 0), -90.0)   # west side, facing east
	_bench(c + Vector3(3.4, 0, 0), 90.0)     # east side, facing west


func _bench(pos: Vector3, yaw_deg: float) -> void:
	_bench_serial += 1
	var marker_name := "Decor_Bench_%03d" % _bench_serial
	pos = _decor_position(marker_name, pos)
	yaw_deg = _decor_yaw(marker_name, yaw_deg)
	var b := Node3D.new()
	b.set_script(load("res://scripts/bench.gd"))
	_tag(b, marker_name)
	add_child(b)
	b.position = pos
	b.rotation_degrees.y = yaw_deg


# ---------------------------------------------------------------------------
# Lawns — greener grass patches around homes and squares so the bare ground
# reads as tended yards instead of one endless dirt field.
# ---------------------------------------------------------------------------
func _lay_lawns() -> void:
	var lawns := [
		[Vector3(-16, 0, -20), Vector2(10, 9)], [Vector3(16, 0, -20), Vector2(12, 9)],
		[Vector3(-27, 0, -40), Vector2(14, 10)], [Vector3(27, 0, -40), Vector2(14, 10)],
		[Vector3(-10, 0, -45), Vector2(11, 9)], [Vector3(10, 0, -45), Vector2(11, 9)],
		[Vector3(-46, 0, -22), Vector2(12, 10)], [Vector3(46, 0, -38), Vector2(10, 9)],
	]
	for l in lawns:
		_lawn_serial += 1
		var marker_name := "Decor_Lawn_%03d" % _lawn_serial
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = l[1]
		mi.mesh = pm
		var mat := StandardMaterial3D.new()
		if ResourceLoader.exists(GRASS_TEX):
			mat.albedo_texture = load(GRASS_TEX)
			mat.uv1_scale = Vector3(l[1].x * 0.45, l[1].y * 0.45, 1)
		mat.albedo_color = Color(0.72, 0.95, 0.62)   # tints the tile greener
		mat.roughness = 1.0
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = _decor_position(marker_name, l[0] as Vector3) + Vector3(0, 0.02, 0)
		mi.rotation_degrees.y = _decor_yaw(marker_name, 0.0)
		_tag(mi, marker_name)
		add_child(mi)


func _on_land(pos: Vector3) -> bool:
	# Strict guard: only solid ground, never the ocean.
	return abs(pos.x) <= LAND_HALF_X and pos.z <= LAND_FRONT_Z and pos.z >= LAND_BACK_Z


## True when a point sits on (or within `margin` metres of) any path segment.
## Every decor placement checks this, so nothing ever blocks a walkway — no
## matter what hand-typed coordinate slipped in.
func _near_path(pos: Vector3, margin: float) -> bool:
	var p := Vector2(pos.x, pos.z)
	for seg in _path_segs:
		var a := Vector2(seg[0].x, seg[0].z)
		var b := Vector2(seg[1].x, seg[1].z)
		var half: float = seg[2] * 0.5 + margin
		var ab := b - a
		var t: float = 0.0
		if ab.length_squared() > 0.0001:
			t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if p.distance_to(a + ab * t) < half:
			return true
	return false


func on_paving(at: Vector3) -> bool:
	var here := to_local(at)
	for pad in _pads:
		if pad.has_point(Vector2(here.x, here.z)):
			return true
	return _near_path(here, 0.0)


func _init_materials() -> void:
	_stone_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(STONE_TEX):
		_stone_mat.albedo_texture = load(STONE_TEX)
	else:
		_stone_mat.albedo_color = Color(0.62, 0.58, 0.5)
	_stone_mat.roughness = 1.0
	_plaza_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(PLAZA_TEX):
		_plaza_mat.albedo_texture = load(PLAZA_TEX)
	else:
		_plaza_mat.albedo_color = Color(0.78, 0.72, 0.6)
	_plaza_mat.roughness = 1.0


# ---------------------------------------------------------------------------
# Paths — a clean Stardew-style grid: one N-S avenue, two E-W streets, and
# L-shaped spurs to the far venues. Segments never overlap; every junction is
# covered by a slightly raised pad so seams and z-fighting can't show.
# ---------------------------------------------------------------------------
func _build_paths() -> void:
	# Main avenue: research-center steps -> plaza -> beach (stops at z=2,
	# before the wooden pier deck; starts at -34.4 so it meets the porch steps
	# instead of z-fighting under them).
	_path(Vector3(0, 0, -34.4), Vector3(0, 0, 2), 3.6)

	# Market street (east-west) through the plaza junction. The east arm runs
	# on to the Banhad Club front; the west arm ends at the dive shop.
	_pad(Vector3(0, 0, -10), 5.4)
	_path(Vector3(-2.6, 0, -10), Vector3(-24, 0, -10), 2.8)
	_path(Vector3(2.6, 0, -10), Vector3(44, 0, -10), 2.8)

	# Residential lane (east-west) past the row of homes.
	_pad(Vector3(0, 0, -30), 4.6)
	_path(Vector3(-2.2, 0, -30), Vector3(-43, 0, -30), 2.4)
	_path(Vector3(2.2, 0, -30), Vector3(43, 0, -30), 2.4)

	# L-shaped spurs down to the island restaurant (west) and music shop (east)
	# — clean right-angle corners, no long diagonals slicing the lawns.
	_pad(Vector3(-43, 0, -30), 3.4)
	_path(Vector3(-43, 0, -31.6), Vector3(-43, 0, -49), 2.4)
	_pad(Vector3(43, 0, -30), 3.4)
	_path(Vector3(43, 0, -31.6), Vector3(43, 0, -49), 2.4)

	# A broad Thai coastal promenade ties the shops and pier together while
	# leaving the pier mouth open.  It gives the town a readable waterfront.
	_pad(Vector3(-27, 0, 1.5), 3.8)
	_path(Vector3(-54, 0, 1.5), Vector3(-3, 0, 1.5), 3.0)
	_pad(Vector3(30, 0, 1.5), 3.8)
	_path(Vector3(7, 0, 1.5), Vector3(54, 0, 1.5), 3.0)


## A square junction pad sitting a hair above the path strips, hiding the seam
## where segments meet (distinct heights — overlapping coplanar boxes shimmer).
func _pad(center: Vector3, width: float) -> void:
	_pad_serial += 1
	var marker_name := "Decor_PathPad_%03d" % _pad_serial
	center = _decor_position(marker_name, center)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.042, width)
	mi.mesh = bm
	var m := _plaza_mat.duplicate() as StandardMaterial3D
	m.uv1_scale = Vector3(width * 0.42, width * 0.42, 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = center + Vector3(0, 0.021, 0)
	_pads.append(Rect2(center.x - width * 0.5, center.z - width * 0.5, width, width))
	mi.rotation_degrees.y = _decor_yaw(marker_name, 0.0)
	_tag(mi, marker_name)
	add_child(mi)


func _path(from: Vector3, to: Vector3, width: float) -> void:
	_path_serial += 1
	var marker_name := "Decor_Path_%03d" % _path_serial
	var d := to - from
	d.y = 0.0
	var length := d.length()
	if length < 0.5:
		return
	var fallback_center := (from + to) * 0.5
	var fallback_yaw := rad_to_deg(atan2(d.x, d.z))
	var center := _decor_position(marker_name, fallback_center)
	var yaw := _decor_yaw(marker_name, fallback_yaw)
	var direction := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
	_path_segs.append([center - direction * length * 0.5, center + direction * length * 0.5, width])
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	# Nearly flush with the ground (3 cm) so feet stop sinking visibly into
	# the slabs; one shared texel density (0.42/m) across EVERY segment and
	# pad keeps the stone tiles the same size and tone town-wide.
	bm.size = Vector3(width, 0.03, length)
	mi.mesh = bm
	var m := _stone_mat.duplicate() as StandardMaterial3D
	m.uv1_scale = Vector3(width * 0.42, length * 0.42, 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = center + Vector3(0, 0.015, 0)
	mi.rotation_degrees.y = yaw
	_tag(mi, marker_name)
	add_child(mi)


# ---------------------------------------------------------------------------
# Trees — diverse Thai flora, on land only, framing and shading the town.
# ---------------------------------------------------------------------------
func _plant_trees() -> void:
	# Shade trees inside the town (mixed species), clear of buildings & paths.
	var inside := [
		[PALM, Vector3(-13, 0, 3), 7.0], [PALM, Vector3(13, 0, 3), 7.2],
		[RATCHA, Vector3(-20, 0, -16), 5.2], [RATCHA, Vector3(21, 0, -16), 5.0],
		[BANANA, Vector3(-19, 0, -24), 3.6], [BANANA, Vector3(19, 0, -26), 3.6],
		[RATCHA, Vector3(-8, 0, -33), 5.4], [PALM, Vector3(9, 0, -34), 7.0],
		[BANANA, Vector3(-14, 0, -42), 3.4], [BANANA, Vector3(15, 0, -43), 3.4],
		[PALM, Vector3(-30, 0, -18), 6.8], [PALM, Vector3(30, 0, -20), 6.8],
		# Avenue flankers — a shaded promenade down the main street.
		[RATCHA, Vector3(-6.8, 0, -13), 5.0], [PALM, Vector3(6.8, 0, -19), 6.6],
		[BANANA, Vector3(-6.8, 0, -27), 3.6], [RATCHA, Vector3(6.8, 0, -25), 5.2],
		# Market street rows.
		[PALM, Vector3(-12, 0, -14), 6.5], [RATCHA, Vector3(12, 0, -14), 5.0],
		[PALM, Vector3(28, 0, -14), 6.4], [BANANA, Vector3(36, 0, -13.5), 3.4],
		# Residential lane rows + house-yard trees.
		[RATCHA, Vector3(-10, 0, -26), 5.0], [PALM, Vector3(10, 0, -26), 6.6],
		[PALM, Vector3(-24, 0, -26.5), 6.4], [BANANA, Vector3(24, 0, -26.5), 3.5],
		[RATCHA, Vector3(-14, 0, -33.5), 4.8], [BANANA, Vector3(14, 0, -33.5), 3.4],
		[PALM, Vector3(-27, 0, -34), 6.5], [RATCHA, Vector3(27, 0, -34), 5.0],
		[BANANA, Vector3(-40, 0, -39), 3.5], [PALM, Vector3(40, 0, -39), 6.6],
		[RATCHA, Vector3(-46, 0, -35), 5.0], [BANANA, Vector3(46, 0, -37), 3.4],
	]
	for t in inside:
		_tree(t[0], t[1], t[2])

	# Beach palm line — iconic coconut palms leaning along the sand (clear of
	# the pier x[-1..7], the stall, the beached boat and the beach bar).
	var beach := [
		[OLD_PALM, Vector3(-32, 0, 2), 7.0], [PALM, Vector3(-38, 0, 4), 6.0],
		[PALM, Vector3(-8, 0, 3), 6.2], [PALM, Vector3(18, 0, 3), 6.8],
		[OLD_PALM, Vector3(22, 0, 4.5), 6.4], [PALM, Vector3(40, 0, 3), 7.0],
		[OLD_PALM, Vector3(46, 0, 4), 6.2], [PALM, Vector3(54, 0, 2), 6.6],
		[PALM, Vector3(-52, 0, 3), 6.8], [OLD_PALM, Vector3(-58, 0, 1), 6.0],
	]
	for t in beach:
		_tree(t[0], t[1], t[2])

	# Framing belt — two staggered rows near the inland edges (all on land).
	var belt := [
		Vector3(-56, 0, -64), Vector3(-36, 0, -66), Vector3(-16, 0, -66),
		Vector3(16, 0, -66), Vector3(36, 0, -66), Vector3(56, 0, -64),
		Vector3(-60, 0, -30), Vector3(-60, 0, -48), Vector3(-60, 0, -12),
		Vector3(60, 0, -30), Vector3(60, 0, -48), Vector3(60, 0, -14),
		Vector3(-46, 0, -62), Vector3(46, 0, -62),
		Vector3(-52, 0, -58), Vector3(52, 0, -58), Vector3(-26, 0, -63),
		Vector3(26, 0, -63), Vector3(-6, 0, -64), Vector3(6, 0, -64),
		Vector3(-58, 0, -40), Vector3(58, 0, -40), Vector3(58, 0, -6),
	]
	for i in belt.size():
		var kind: String = PALM if i % 2 == 0 else RATCHA
		_tree(kind, belt[i], 7.0 if kind == PALM else 5.2)


func _tree(path: String, pos: Vector3, h: float) -> void:
	_tree_serial += 1
	var marker_name := "Decor_Tree_%03d" % _tree_serial
	var fallback_yaw := float(int(pos.x * 13.0 + pos.z * 7.0) % 360)
	pos = _decor_position(marker_name, pos)
	if not _on_land(pos) or not ResourceLoader.exists(path):
		return
	# Trunks need extra clearance so canopies don't hang over the walkway.
	if _near_path(pos, 1.6):
		return
	var scene := load(path) as PackedScene
	if scene == null:
		return
	var inst := scene.instantiate()
	add_child(inst)
	inst.position = pos
	inst.rotation_degrees.y = _decor_yaw(marker_name, fallback_yaw)
	_tag(inst, marker_name)
	ModelUtils.scale_to_height(inst, h)
	ModelUtils.ground_model(inst, pos.y)
	if not Engine.is_editor_hint():
		Solid.post(self, pos, TRUNK_RADIUS.get(path, 0.25), 2.6)
	var meshes := inst.find_children("*", "MeshInstance3D", true)
	if meshes.size() > 0:
		var fm := meshes[0] as MeshInstance3D
		if fm and not ModelUtils.has_vertex_normals(fm):
			ModelUtils.generate_normals_for_all(inst)


# ---------------------------------------------------------------------------
# Flowers & grass — dreamy, dense, framing houses and paths (land only).
# ---------------------------------------------------------------------------
func _scatter_flora() -> void:
	# Lavender + tropical flower beds along the avenue and around homes.
	var beds := [
		[LAVENDER, Vector3(-3, 0, -22)], [LAVENDER, Vector3(3, 0, -28)],
		[LAVENDER, Vector3(-4, 0, -34)], [LAVENDER, Vector3(4, 0, -16)],
		[TROPICAL, Vector3(-7, 0, -25)], [TROPICAL, Vector3(7, 0, -31)],
		[TROPICAL, Vector3(-10, 0, -12)], [TROPICAL, Vector3(10, 0, -14)],
		[LAVENDER, Vector3(-28, 0, -12)], [TROPICAL, Vector3(28, 0, -14)],
		[LAVENDER, Vector3(-34, 0, -28)], [TROPICAL, Vector3(34, 0, -30)],
		[TROPICAL, Vector3(-30, 0, -44)], [LAVENDER, Vector3(30, 0, -46)],
		[LAVENDER, Vector3(-16, 0, -36)], [TROPICAL, Vector3(16, 0, -38)],
		# Residential lane front yards.
		[LAVENDER, Vector3(-8, 0, -28.5)], [TROPICAL, Vector3(8, 0, -28.5)],
		[TROPICAL, Vector3(-16, 0, -31.8)], [LAVENDER, Vector3(16, 0, -31.8)],
		[LAVENDER, Vector3(-22, 0, -33)], [TROPICAL, Vector3(22, 0, -33)],
		[TROPICAL, Vector3(-38, 0, -32)], [LAVENDER, Vector3(38, 0, -33)],
		# Market street planters.
		[LAVENDER, Vector3(-16, 0, -8.5)], [TROPICAL, Vector3(16, 0, -12)],
		[TROPICAL, Vector3(32, 0, -12)], [LAVENDER, Vector3(-20, 0, -12)],
	]
	for b in beds:
		_flora(b[0], b[1], 0.8)
	# Bushes & ferns for volume.
	var greens := [
		[BUSH, Vector3(-12, 0, -20)], [BUSH, Vector3(12, 0, -22)],
		[BUSH, Vector3(-22, 0, -36)], [BUSH, Vector3(22, 0, -38)],
		[BUSH, Vector3(-9, 0, -30)], [BUSH, Vector3(9, 0, -36)],
		[FERN, Vector3(-6, 0, -30)], [FERN, Vector3(6, 0, -32)],
		[FERN, Vector3(-24, 0, -22)], [FERN, Vector3(24, 0, -24)],
		[FERN, Vector3(-40, 0, -34)], [FERN, Vector3(40, 0, -36)],
	]
	for g in greens:
		_flora(g[0], g[1], 1.0)
	# Dense grass tufts threaded along the paths and lawns.
	var grass := [
		Vector3(-2, 0, -24), Vector3(2, 0, -26), Vector3(-2, 0, -32),
		Vector3(2, 0, -18), Vector3(-5, 0, -20), Vector3(5, 0, -30),
		Vector3(-11, 0, -16), Vector3(11, 0, -18), Vector3(-17, 0, -28),
		Vector3(17, 0, -30), Vector3(-26, 0, -28), Vector3(27, 0, -30),
		Vector3(-19, 0, -10), Vector3(19, 0, -12), Vector3(-36, 0, -50),
		Vector3(37, 0, -50), Vector3(-13, 0, -44), Vector3(13, 0, -45),
		Vector3(-8, 0, -27), Vector3(8, 0, -32), Vector3(-24, 0, -32),
		Vector3(24, 0, -28), Vector3(-32, 0, -32), Vector3(33, 0, -28),
		Vector3(-12, 0, -8), Vector3(24, 0, -12.5), Vector3(38, 0, -8.5),
		Vector3(-40, 0, -28), Vector3(40, 0, -32),
	]
	for p in grass:
		_flora(GRASS, p, 0.5)


func _flora(path: String, pos: Vector3, h: float) -> void:
	_flora_serial += 1
	var marker_name := "Decor_Flora_%03d" % _flora_serial
	var fallback_yaw := float(int(pos.x * 31.0 + pos.z * 17.0) % 360)
	pos = _decor_position(marker_name, pos)
	if not _on_land(pos) or not ResourceLoader.exists(path):
		return
	if _near_path(pos, 0.5):
		return
	var scene := load(path) as PackedScene
	if scene == null:
		return
	var inst := scene.instantiate()
	add_child(inst)
	inst.position = pos
	inst.rotation_degrees.y = _decor_yaw(marker_name, fallback_yaw)
	_tag(inst, marker_name)
	ModelUtils.scale_to_height(inst, h)
	ModelUtils.ground_model(inst, pos.y)
	if path != GRASS and not Engine.is_editor_hint():
		var spread: Vector3 = ModelUtils._get_combined_aabb(inst).size * inst.scale
		Solid.post(self, pos, clampf(maxf(spread.x, spread.z) * 0.42, 0.3, 1.1), 0.9, GroundNav.SOFT_LAYER)
	var meshes := inst.find_children("*", "MeshInstance3D", true)
	if meshes.size() > 0:
		var fm := meshes[0] as MeshInstance3D
		if fm and not ModelUtils.has_vertex_normals(fm):
			ModelUtils.generate_normals_for_all(inst)


# ---------------------------------------------------------------------------
# Street lamps — warm cast-iron poles along the lanes. Cheap primitives + one
# small shadowless OmniLight each (web-safe), cozy Stardew glow after dusk.
# ---------------------------------------------------------------------------
func _place_lamps() -> void:
	var spots := [
		Vector3(-4.6, 0, -15), Vector3(4.6, 0, -23), Vector3(-4.6, 0, -31),
		Vector3(-14, 0, -12.2), Vector3(14, 0, -12.2),
		Vector3(-20, 0, -31.8), Vector3(20, 0, -31.8),
		Vector3(4.6, 0, -7),
	]
	for p in spots:
		_lamp(p)


func _lamp(pos: Vector3) -> void:
	_lamp_serial += 1
	var marker_name := "Decor_Lamp_%03d" % _lamp_serial
	pos = _decor_position(marker_name, pos)
	if not _on_land(pos) or _near_path(pos, 0.4):
		return
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.collision_mask = 0
	_tag(root, marker_name)
	add_child(root)
	root.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.25, 2.7, 0.25)
	col.shape = bs
	col.position = Vector3(0, 1.35, 0)
	root.add_child(col)

	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.08
	cyl.height = 2.6
	pole.mesh = cyl
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.16, 0.17, 0.2)
	pm.roughness = 0.6
	pm.metallic = 0.4
	pole.material_override = pm
	pole.position = Vector3(0, 1.3, 0)
	root.add_child(pole)

	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	bulb.mesh = sph
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.85, 0.6)
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.78, 0.45)
	bm.emission_energy_multiplier = 2.2
	bulb.material_override = bm
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.position = Vector3(0, 2.62, 0)
	bulb.add_to_group("night_light")
	root.add_child(bulb)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.55)
	light.light_energy = 2.2
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = Vector3(0, 2.5, 0)
	light.add_to_group("night_light")
	root.add_child(light)


# ---------------------------------------------------------------------------
# Ambient animals
# ---------------------------------------------------------------------------
func _spawn_animals() -> void:
	# Yaw fixes measured per original GLB: dog's head is on +X (90), cat's head
	# is on +Z (180), and the gull already faces -Z (0). The rigged cat's
	# armature export has its visual forward reversed relative to the source
	# preview, so it receives its correction only when that rigged GLB is loaded.
	var prowl := {"bob": 0.010, "freq": 7.0, "pitch": 0.010, "roll": 0.006}
	var trot := {"bob": 0.014, "freq": 7.5, "pitch": 0.014, "roll": 0.008}
	# Speeds are measured against each rig's stride length. The former 1.0–1.8
	# m/s values made this low-poly walk cycle look like it was skating.
	_animal(CAT, Vector3(-8, 0, -14), false, 0.4, 5.0, 0.54, 180.0, prowl)
	_animal(CAT, Vector3(18, 0, -33), false, 0.38, 4.5, 0.50, 180.0, prowl)
	_animal(DOG, Vector3(12, 0, -22), false, 0.55, 7.0, 0.94, 90.0, trot)
	_animal(DOG, Vector3(-24, 0, -33), false, 0.5, 6.0, 0.84, 90.0, trot)
	_animal(DOG, Vector3(16, 0, 2), false, 0.52, 5.0, 0.80, 90.0, trot)
	# Gulls soar over the bay and the beach line.
	_animal(BIRD, Vector3(-10, 0, 10), true, 0.35, 10.0, 2.2, 0.0, {})
	_animal(BIRD, Vector3(20, 0, 14), true, 0.35, 13.0, 2.5, 0.0, {})
	_animal(BIRD, Vector3(-36, 0, 6), true, 0.32, 9.0, 2.0, 0.0, {})
	_animal(BIRD, Vector3(42, 0, 12), true, 0.35, 12.0, 2.3, 0.0, {})


func _animal(path: String, pos: Vector3, bird: bool, h: float, radius: float, spd: float, yaw_fix: float = 0.0, gait: Dictionary = {}) -> void:
	_animal_serial += 1
	var marker_name := "Decor_Animal_%03d" % _animal_serial
	pos = _decor_position(marker_name, pos)
	if not ResourceLoader.exists(path):
		return
	if Engine.is_editor_hint():
		var scene := load(path) as PackedScene
		if scene:
			var preview := scene.instantiate()
			add_child(preview)
			preview.position = pos + (Vector3.UP * 8.0 if bird else Vector3.ZERO)
			preview.rotation_degrees.y = _decor_yaw(marker_name, yaw_fix)
			_tag(preview, marker_name)
			ModelUtils.scale_to_height(preview, h)
			if not bird:
				ModelUtils.ground_model(preview, pos.y)
		return
	var n := Node3D.new()
	n.set_script(load("res://scripts/ambient_animal.gd"))
	_tag(n, marker_name)
	n.position = pos
	n.model_path = path
	n.height_m = h
	n.is_bird = bird
	n.species = "bird" if bird else ("cat" if path == CAT else "dog")
	n.wander_radius = radius
	n.speed = spd
	n.model_yaw_fix_deg = yaw_fix
	n.rigged_yaw_offset_deg = 180.0 if path == CAT else 0.0
	if not bird:
		n.limit_wander_to_area = true
		n.wander_min_x = -LAND_HALF_X + 0.5
		n.wander_max_x = LAND_HALF_X - 0.5
		n.wander_min_z = LAND_BACK_Z + 0.5
		n.wander_max_z = LAND_FRONT_Z - 0.5
	if gait.has("bob"):
		n.gait_bob = gait["bob"]
		n.gait_freq = gait["freq"]
		n.gait_pitch = gait["pitch"]
		n.gait_roll = gait["roll"]
	if bird:
		n.fly_height = 8.0
	add_child(n)
