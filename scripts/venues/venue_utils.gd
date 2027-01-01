class_name VenueUtils

## Shared helpers for the open-world venues (restaurant, clubs, music shop).
## Everything is built in world space as children of a venue root so the player
## walks straight in — no scene cut.

## Instance a model, scale + ground it, optionally add collision. Returns the
## instance (already added to `parent`) or null.
static func place(parent: Node, model_path: String, pos: Vector3, rot_y_deg: float, height_m: float, collide: bool = true) -> Node3D:
	if not ResourceLoader.exists(model_path):
		return null
	var scene := load(model_path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	parent.add_child(inst)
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
	return inst


## A real enclosing building shell: floor, four walls with a front doorway on
## the +Z face, a swinging door (E to open) and a flat roof. Venues stop being
## open-air platforms and become shops you genuinely walk into.
## `size` = (width, height, depth), built around the parent's local origin.
static func shell(parent: Node, size: Vector3, wall_color: Color, trim_color: Color, door_w: float = 2.4) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var t := 0.3   # wall thickness
	# Interior floor.
	var floor_mat_color := wall_color.darkened(0.55)
	_solid(parent, Vector3(0, -0.04, 0), Vector3(w - 0.2, 0.1, d - 0.2), floor_mat_color, false)
	# Back and side walls.
	_solid(parent, Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, t), wall_color, true)
	_solid(parent, Vector3(-w * 0.5, h * 0.5, 0), Vector3(t, h, d), wall_color, true)
	_solid(parent, Vector3(w * 0.5, h * 0.5, 0), Vector3(t, h, d), wall_color, true)
	# Front wall in two segments around the doorway.
	var seg := (w - door_w) * 0.5
	_solid(parent, Vector3(-(door_w * 0.5 + seg * 0.5), h * 0.5, d * 0.5), Vector3(seg, h, t), wall_color, true)
	_solid(parent, Vector3(door_w * 0.5 + seg * 0.5, h * 0.5, d * 0.5), Vector3(seg, h, t), wall_color, true)
	# Lintel above the door + trim band.
	var lintel_h := h - 2.6
	if lintel_h > 0.1:
		_solid(parent, Vector3(0, 2.6 + lintel_h * 0.5, d * 0.5), Vector3(door_w, lintel_h, t), wall_color, true)
	_solid(parent, Vector3(0, h - 0.25, d * 0.5 + 0.06), Vector3(w, 0.5, 0.06), trim_color, false)
	# Flat roof with a slight overhang.
	_solid(parent, Vector3(0, h + 0.12, 0), Vector3(w + 0.7, 0.25, d + 0.7), wall_color.darkened(0.25), true)
	# The swinging door, hinged on the left side of the doorway.
	var door := Node3D.new()
	door.set_script(load("res://scripts/venues/venue_door.gd"))
	door.door_width = door_w
	parent.add_child(door)
	door.position = Vector3(-door_w * 0.5, 0, d * 0.5)


static func _solid(parent: Node, center: Vector3, sz: Vector3, color: Color, collide: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mi.material_override = mat
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		parent.add_child(body)
		body.position = center
		body.add_child(mi)
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		col.shape = bs
		body.add_child(col)
	else:
		parent.add_child(mi)
		mi.position = center


## A clean stylized acoustic guitar built from primitives (the guitar GLB
## renders broken). Neck points +Y, front faces +Z; the caller poses it.
static func guitar(parent: Node) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.78, 0.55, 0.3)
	wood.roughness = 0.5
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.25, 0.16, 0.1)
	dark.roughness = 0.6

	var body := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.19
	bc.bottom_radius = 0.19
	bc.height = 0.07
	body.mesh = bc
	body.material_override = wood
	body.rotation_degrees.x = 90.0
	body.position = Vector3(0, 0.19, 0)
	root.add_child(body)

	var hole := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.055
	hc.bottom_radius = 0.055
	hc.height = 0.012
	hole.mesh = hc
	hole.material_override = dark
	hole.rotation_degrees.x = 90.0
	hole.position = Vector3(0, 0.24, 0.033)
	root.add_child(hole)

	var neck := MeshInstance3D.new()
	var nb := BoxMesh.new()
	nb.size = Vector3(0.05, 0.5, 0.03)
	neck.mesh = nb
	neck.material_override = dark
	neck.position = Vector3(0, 0.56, 0.012)
	root.add_child(neck)

	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.075, 0.13, 0.032)
	head.mesh = hb
	head.material_override = wood
	head.position = Vector3(0, 0.87, 0.012)
	root.add_child(head)

	var strings := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.03, 0.63, 0.004)
	strings.mesh = sb
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color(0.9, 0.9, 0.92)
	silver.metallic = 0.6
	silver.roughness = 0.3
	strings.material_override = silver
	strings.position = Vector3(0, 0.5, 0.032)
	root.add_child(strings)
	return root


## A wooden chair with the middle of its seat at `seat`, the sitter looking
## along the parent's -Z.
static func sit_chair(parent: Node, seat: Vector3) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.35, 0.2)
	wood.roughness = 0.85
	var base := Vector3(seat.x, 0.0, seat.z)
	_chair_box(parent, seat + Vector3(0, -0.025, 0), Vector3(0.44, 0.05, 0.44), wood)
	for lx in [-0.18, 0.18]:
		for lz in [-0.18, 0.18]:
			_chair_box(parent, base + Vector3(lx, seat.y * 0.5 - 0.02, lz), Vector3(0.05, seat.y - 0.04, 0.05), wood)
	_chair_box(parent, seat + Vector3(0, 0.36, 0.21), Vector3(0.44, 0.34, 0.05), wood)


static func _chair_box(parent: Node, center: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = center


## A round stool under somebody who sits down in the open, with its top at
## `seat`. It goes away together with `keeper`.
static func stool(parent: Node, seat: Vector3, keeper: Node) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	wood.roughness = 0.9
	var stool_mesh := MeshInstance3D.new()
	var drum := CylinderMesh.new()
	drum.top_radius = 0.2
	drum.bottom_radius = 0.17
	drum.height = seat.y
	stool_mesh.mesh = drum
	stool_mesh.material_override = wood
	parent.add_child(stool_mesh)
	stool_mesh.position = Vector3(seat.x, seat.y * 0.5, seat.z)
	keeper.tree_exiting.connect(stool_mesh.queue_free)


## A coloured point light — the workhorse for neon venues.
static func neon(parent: Node, pos: Vector3, color: Color, energy: float = 3.0, rng: float = 12.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	parent.add_child(l)
	l.position = pos
	return l


## A flat coloured floor (dance floor, dining deck, stage). It has no collision,
## so it lies flush with the ground: `pos.y` is the height of its top, and a
## few centimetres is all that feet can hide.
static func platform(parent: Node, pos: Vector3, size: Vector2, color: Color, emissive: float = 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, 0.08, size.y)
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	if emissive > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emissive
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	mesh.position = pos + Vector3.DOWN * 0.04
	return mesh


## A glowing emissive sign-ish panel (back wall accent, neon strip).
static func glow_panel(parent: Node, pos: Vector3, size: Vector2, color: Color, energy: float = 4.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos
	return mi


## Spawn a talkable/idle NPC using the shared npc.gd. Returns the node.
static func npc(parent: Node, char_name: String, pos: Vector3, yaw: float, display: String, lines: Array, opts: Dictionary = {}) -> Node3D:
	var base := "res://assets/characters/%s/%s" % [char_name, char_name]
	if not ResourceLoader.exists(base + ".glb"):
		return null
	var n := Node3D.new()
	n.set_script(load("res://scripts/npc.gd"))
	n.position = pos
	n.display_name = display
	n.model_path = base + ".glb"
	n.anims_path = base + "_animations.tres"
	n.prompt = opts.get("prompt", "Chat with " + display)
	n.face_yaw_deg = yaw
	n.wander = opts.get("wander", false)
	n.wander_radius = opts.get("wander_radius", 3.0)
	n.lines = PackedStringArray(lines)
	n.npc_id = opts.get("id", "")
	n.affinity_threshold = opts.get("threshold", 3)
	n.friend_lines = PackedStringArray(opts.get("friend", []))
	n.contact_name = opts.get("contact_name", display)
	n.contact_title = opts.get("contact_title", "")
	n.contact_line = opts.get("contact_line", "")
	parent.add_child(n)
	return n
