class_name ModelUtils

## Ground a model so its mesh bottom sits at the given y_offset in world space.
## y_offset=0 → flat ground. y_offset=terrain_height → terrain surface.
## Call AFTER adding the node to the scene tree and AFTER setting scale.
static func ground_model(node: Node3D, y_offset: float = 0.0) -> void:
	var min_y := INF
	for child in node.find_children("*", "MeshInstance3D"):
		var mi = child as MeshInstance3D
		if mi and mi.mesh:
			var aabb = mi.get_aabb()
			for corner_idx in 8:
				var corner = aabb.get_endpoint(corner_idx)
				var world_y = mi.to_global(corner).y
				if world_y < min_y:
					min_y = world_y
	if min_y != INF:
		node.position.y -= min_y - y_offset

## Add box collision to a model using its AABB.
## Only use on STATIC environment pieces, not on moving characters.
static func add_collision(node: Node3D, collision_layer: int = 1) -> void:
	var aabb = _get_combined_aabb(node)
	if aabb.size.length() == 0:
		return
	var static_body = StaticBody3D.new()
	static_body.collision_layer = collision_layer
	static_body.collision_mask = 0
	var col_shape = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = aabb.size
	col_shape.shape = box
	col_shape.position = aabb.get_center() - node.global_position if node.is_inside_tree() else aabb.get_center()
	static_body.add_child(col_shape)
	node.add_child(static_body)

## Add per-part convex hull collision for props and environment models.
## Takes the top 25 parts by AABB volume, creates one convex hull per part.
const MAX_HULLS := 25
static func add_per_part_convex_collision(node: Node3D, collision_layer: int = 1) -> void:
	var meshes = node.find_children("*", "MeshInstance3D")

	# Compute AABB volume for each part
	var parts: Array[Dictionary] = []
	for child in meshes:
		var mi = child as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var aabb = mi.get_aabb()
		var vol = aabb.size.x * aabb.size.y * aabb.size.z
		parts.append({"mesh": mi, "volume": vol})

	# Sort by volume descending and take top MAX_HULLS
	parts.sort_custom(func(a, b): return a["volume"] > b["volume"])
	var filtered: Array[MeshInstance3D] = []
	for i in min(parts.size(), MAX_HULLS):
		filtered.append(parts[i]["mesh"])

	# Create convex hull for each surviving part
	for mi in filtered:
		mi.create_convex_collision(true, true)
		# Set collision layer on the StaticBody3D that create_convex_collision added
		for i in range(mi.get_child_count() - 1, -1, -1):
			if mi.get_child(i) is StaticBody3D:
				var sb = mi.get_child(i) as StaticBody3D
				sb.collision_layer = collision_layer
				sb.collision_mask = 0
				break

## Set animation loop modes on an AnimationPlayer.
static func set_animation_loops(anim_player: AnimationPlayer) -> void:
	var _loop_anims = ["idle", "walk", "run", "swim", "fly", "crawl", "strafe", "sprint"]
	var oneshot_anims = ["jump", "attack", "slash", "shoot", "hurt", "die", "death",
		"fall", "climb", "dive", "hit", "cast", "throw", "reload", "pick_up"]

	for anim_name in anim_player.get_animation_list():
		var anim = anim_player.get_animation(anim_name)
		if not anim:
			continue

		var lower_name = anim_name.to_lower()
		var is_oneshot = false
		for keyword in oneshot_anims:
			if keyword in lower_name:
				is_oneshot = true
				break

		if is_oneshot:
			anim.loop_mode = Animation.LOOP_NONE
		else:
			anim.loop_mode = Animation.LOOP_LINEAR

## Returns the world-space height of a node's combined mesh AABB.
static func measure_height(node: Node3D) -> float:
	var min_y := INF
	var max_y := -INF
	for child in node.find_children("*", "MeshInstance3D"):
		var mi = child as MeshInstance3D
		if mi and mi.mesh:
			for corner_idx in 8:
				var corner = mi.get_aabb().get_endpoint(corner_idx)
				var world_y = mi.to_global(corner).y
				min_y = min(min_y, world_y)
				max_y = max(max_y, world_y)
	return max_y - min_y if min_y != INF else 0.0

## Scale a node so its world-space height matches target_meters.
static func scale_to_height(node: Node3D, target_meters: float) -> void:
	var current = measure_height(node)
	if current < 0.001:
		return
	var factor = target_meters / current
	node.scale *= factor

## Scale a character and stand it on its parent's origin. The parent may be on a
## saddle or two metres under water, so world height 0 is not its floor.
static func setup_character_for_movement(node: Node3D, target_height: float = 1.8) -> void:
	scale_to_height(node, target_height)
	var holder := node.get_parent() as Node3D
	ground_model(node, holder.global_position.y if holder else 0.0)

## Apply orientation correction for Tripo models. Call ONLY if models face wrong.
static func fix_orientation(node: Node3D, angle_degrees: float = 180.0) -> void:
	node.rotation_degrees.y += angle_degrees

## Compute the combined AABB of all MeshInstance3D children.
static func _get_combined_aabb(node: Node3D) -> AABB:
	var combined := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D"):
		var mesh_instance = child as MeshInstance3D
		if mesh_instance and mesh_instance.mesh:
			var child_aabb = mesh_instance.mesh.get_aabb()
			var child_transform = node.global_transform.inverse() * mesh_instance.global_transform
			var transformed_aabb = child_transform * child_aabb
			if first:
				combined = transformed_aabb
				first = false
			else:
				combined = combined.merge(transformed_aabb)
	return combined

## Apply self-illumination to a mesh to fix missing normals lighting issues.
static func apply_self_illumination(mesh_instance: MeshInstance3D, emission_energy: float = 0.3) -> StandardMaterial3D:
	var base_mat = mesh_instance.get_active_material(0)

	var emissive_mat = StandardMaterial3D.new()
	emissive_mat.emission_enabled = true
	emissive_mat.emission = Color(1.0, 1.0, 1.0)
	emissive_mat.emission_energy_multiplier = emission_energy

	if base_mat is StandardMaterial3D:
		var orig = base_mat as StandardMaterial3D
		emissive_mat.albedo_texture = orig.albedo_texture
		emissive_mat.albedo_color = orig.albedo_color
		emissive_mat.roughness = orig.roughness
		emissive_mat.metallic = orig.metallic

	emissive_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh_instance.material_override = emissive_mat

	return emissive_mat

static func apply_self_illumination_to_all(node: Node3D, emission_energy: float = 0.3) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			apply_self_illumination(child, emission_energy)
		apply_self_illumination_to_all(child, emission_energy)

## Tint every surface material of a model. Used to differentiate NPCs that
## reuse the same character GLB — a shifted albedo reads as different clothes.
## Materials are duplicated per-instance so shared GLB materials stay untouched.
static func apply_tint(node: Node3D, tint: Color) -> void:
	# Soften toward white so the shift reads as different CLOTHING tones, not
	# a full-body colour wash (a strong tint turned skin bright red once).
	var soft := Color(
		lerpf(1.0, tint.r, 0.45),
		lerpf(1.0, tint.g, 0.45),
		lerpf(1.0, tint.b, 0.45))
	for child in node.find_children("*", "MeshInstance3D"):
		var mi := child as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = dup.albedo_color * soft
				mi.set_surface_override_material(s, dup)

## Recenter a model so its visual XZ center lands exactly on the node's
## position. Many prop GLBs have an off-center origin, which makes chairs and
## furniture appear shifted from where code placed them.
static func center_model_xz(node: Node3D) -> void:
	var ab := _get_combined_aabb(node)
	if ab.size.length_squared() < 0.0001:
		return
	var c := ab.get_center()
	var world_center := node.to_global(Vector3(c.x, 0.0, c.z))
	var offset := world_center - node.global_position
	offset.y = 0.0
	node.global_position -= offset

## Check if a mesh has vertex normals by examining its surface format.
static func has_vertex_normals(mesh_instance: MeshInstance3D) -> bool:
	var mesh = mesh_instance.mesh
	if not mesh:
		return false
	if mesh.get_surface_count() > 0:
		var format = mesh.surface_get_format(0)
		return (format & ArrayMesh.ARRAY_FORMAT_NORMAL) != 0
	return false

## Regenerate vertex normals (and tangents when UVs exist) for every
## MeshInstance3D in a node tree. Some community GLBs deliberately have only
## POSITION data; asking SurfaceTool for tangents on those emits an engine error.
static func generate_normals_for_all(node: Node3D) -> void:
	for child in node.find_children("*", "MeshInstance3D"):
		var mi = child as MeshInstance3D
		if not mi or not mi.mesh:
			continue
		var old_mesh = mi.mesh
		var new_mesh = ArrayMesh.new()
		for surface_idx in old_mesh.get_surface_count():
			var st = SurfaceTool.new()
			st.create_from(old_mesh, surface_idx)
			st.generate_normals()
			var format: int = old_mesh.surface_get_format(surface_idx)
			if (format & ArrayMesh.ARRAY_FORMAT_TEX_UV) != 0:
				st.generate_tangents()
			st.commit(new_mesh)
			var mat = old_mesh.surface_get_material(surface_idx)
			if mat:
				new_mesh.surface_set_material(surface_idx, mat)
		mi.mesh = new_mesh


## Height, above the model's lowest point, of the surface people sit on: the
## highest level patch near its middle that is no higher than a knee.
static func seat_height(node: Node3D, highest: float = 0.66) -> float:
	var key := "%s@%.3f" % [node.scene_file_path, node.scale.y]
	if not _seat_heights.has(key):
		_seat_heights[key] = _find_seat(node, highest)
	return _seat_heights[key]


static var _seat_heights := {}
const _PATCH := 0.025


static func _find_seat(node: Node3D, highest: float) -> float:
	var middle := node.to_global(_get_combined_aabb(node).get_center())
	var floor_y := INF
	var patches: Array[Vector2] = []
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var faces := mesh.global_transform * mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var normal := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
			var centre := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
			floor_y = minf(floor_y, centre.y)
			if absf(normal.y) > 0.75 * normal.length() and Vector2(centre.x - middle.x, centre.z - middle.z).length() < 0.24:
				patches.append(Vector2(centre.y, normal.length() * 0.5))
	patches.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x > b.x)
	var area := 0.0
	for patch in patches:
		if patch.x - floor_y > highest:
			continue
		area += patch.y
		if area > _PATCH:
			return patch.x - floor_y
	return 0.45
