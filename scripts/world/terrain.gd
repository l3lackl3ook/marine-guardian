class_name Terrain
extends StaticBody3D

## Ground that is drawn and walked on from one height function. The drawn grid
## may be fine where people walk and coarse where nobody goes. The carried grid
## is even, as the physics engine wants it.

var _height: Callable


## `xs` and `zs` are the lines of the drawn grid, `height` answers for (x, z).
static func lay(world: Node, height: Callable, xs: PackedFloat32Array, zs: PackedFloat32Array, material: Material) -> Terrain:
	var made := Terrain.new()
	made.name = "Ground"
	made._height = height
	made.collision_layer = 1
	made.collision_mask = 0
	made.set_meta(Footing.TAG, Footing.ASK)
	world.add_child(made)
	made._draw(xs, zs, material)
	return made


## Grid lines from stops like [from, step, to, step, to].
static func lines(stops: Array) -> PackedFloat32Array:
	var made := PackedFloat32Array([stops[0]])
	for i in range(1, stops.size(), 2):
		var from := made[made.size() - 1]
		var pieces := maxi(roundi((float(stops[i + 1]) - from) / float(stops[i])), 1)
		for piece in pieces:
			made.append(lerpf(from, stops[i + 1], (piece + 1.0) / pieces))
	return made


## Makes the ground inside `area` (x, z) solid, sampled every `cell` metres.
func carry(area: Rect2, cell: float) -> void:
	var wide := roundi(area.size.x / cell) + 1
	var deep := roundi(area.size.y / cell) + 1
	var heights := PackedFloat32Array()
	heights.resize(wide * deep)
	for j in deep:
		for i in wide:
			heights[j * wide + i] = float(_height.call(area.position.x + i * cell, area.position.y + j * cell)) / cell
	var field := HeightMapShape3D.new()
	field.map_width = wide
	field.map_depth = deep
	field.map_data = heights
	var shape := CollisionShape3D.new()
	shape.shape = field
	shape.scale = Vector3.ONE * cell
	shape.position = Vector3(area.position.x + (wide - 1) * cell * 0.5, 0.0, area.position.y + (deep - 1) * cell * 0.5)
	add_child(shape)


func _draw(xs: PackedFloat32Array, zs: PackedFloat32Array, material: Material) -> void:
	var wide := xs.size()
	var deep := zs.size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var corners := PackedInt32Array()
	points.resize(wide * deep)
	normals.resize(wide * deep)
	for j in deep:
		for i in wide:
			points[j * wide + i] = Vector3(xs[i], _height.call(xs[i], zs[j]), zs[j])
	for j in deep:
		for i in wide:
			var across := points[j * wide + mini(i + 1, wide - 1)] - points[j * wide + maxi(i - 1, 0)]
			var along := points[mini(j + 1, deep - 1) * wide + i] - points[maxi(j - 1, 0) * wide + i]
			normals[j * wide + i] = along.cross(across).normalized()
	for j in deep - 1:
		for i in wide - 1:
			var a := j * wide + i
			corners.append_array([a, a + 1, a + wide, a + 1, a + wide + 1, a + wide])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var seen := MeshInstance3D.new()
	seen.name = "Seen"
	seen.mesh = mesh
	seen.material_override = material
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seen)
