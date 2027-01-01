class_name GroundNav
extends RefCounted

## Walkable ground as a grid, read once from the physics world after a scene is
## built. People and animals ask it for a path around houses, trees and flower
## beds, so nobody is steered through a wall or left pushing against one.

## Bodies on this layer stop townsfolk and pets but not the player: soft plants.
const SOFT_LAYER := 16
## Bodies of people. They stop the player and are left out of the survey.
const PEOPLE_LAYER := 32
const BODY_RADIUS := 0.32
const REACH := 6

static var current: GroundNav

var _grid := AStarGrid2D.new()
var _heights := PackedFloat32Array()
var _area: Rect2
var _cell: float


## Reads the scene that `owner` belongs to. Await it: shapes added this frame
## only exist for queries after the physics server has stepped.
static func survey(owner: Node3D, area: Rect2, cell := 0.6, lowest := -0.2) -> GroundNav:
	current = null
	await owner.get_tree().physics_frame
	await owner.get_tree().physics_frame
	if not owner.is_inside_tree():
		return null
	var nav := GroundNav.new()
	nav._read(owner.get_world_3d().direct_space_state, area, cell, lowest)
	current = nav
	return nav


## Points to walk through from one place to another, or none if there is no way.
static func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	if current == null:
		return PackedVector3Array([to])
	return current._route(from, to)


static func height_at(point: Vector3) -> float:
	if current == null or not current._area.has_point(Vector2(point.x, point.z)):
		return point.y
	var high: float = current._heights[current._index(current._cell_of(point))]
	return high if is_finite(high) else point.y


static func is_open(point: Vector3) -> bool:
	return current == null or (current._area.has_point(Vector2(point.x, point.z)) \
		and not current._grid.is_point_solid(current._cell_of(point)))


## Whether a pet can trot straight from one place to the other.
static func clear_between(from: Vector3, to: Vector3) -> bool:
	return current == null or (is_open(to) and current._clear_line(current._cell_of(from), current._cell_of(to)))


## A reachable resting place within `radius` of `home`, or INF when boxed in.
static func stroll_point(home: Vector3, radius: float) -> Vector3:
	for _attempt in 12:
		var way := Vector2.from_angle(randf() * TAU) * radius * sqrt(randf())
		var point := home + Vector3(way.x, 0.0, way.y)
		if is_open(point):
			return point
	return Vector3.INF


func _read(space: PhysicsDirectSpaceState3D, area: Rect2, cell: float, lowest: float) -> void:
	_area = area
	_cell = cell
	var size := Vector2i(ceili(area.size.x / cell), ceili(area.size.y / cell))
	_grid.region = Rect2i(Vector2i.ZERO, size)
	_grid.cell_size = Vector2(cell, cell)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_heights.resize(size.x * size.y)
	var body := CapsuleShape3D.new()
	body.radius = BODY_RADIUS
	body.height = 1.3
	var standing := PhysicsShapeQueryParameters3D.new()
	standing.shape = body
	standing.collision_mask = 1 | SOFT_LAYER
	var down := PhysicsRayQueryParameters3D.new()
	down.collision_mask = 1
	for y in size.y:
		for x in size.x:
			var at := _centre(Vector2i(x, y))
			down.from = Vector3(at.x, 1.5, at.y)
			down.to = Vector3(at.x, lowest - 0.3, at.y)
			var ground := space.intersect_ray(down)
			var floor_y: float = ground["position"].y if ground else INF
			var open := is_finite(floor_y) and floor_y > lowest and floor_y < 0.6
			if open:
				standing.transform = Transform3D(Basis(), Vector3(at.x, floor_y + 0.95, at.y))
				open = space.intersect_shape(standing, 1).is_empty()
			_heights[y * size.x + x] = floor_y
			if not open:
				_grid.set_point_solid(Vector2i(x, y))


func _route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := _nearest_open(_cell_of(from))
	var goal := _nearest_open(_cell_of(to))
	if start.x < 0 or goal.x < 0:
		return PackedVector3Array()
	var cells := _grid.get_id_path(start, goal)
	if cells.is_empty():
		return PackedVector3Array()
	var points := PackedVector3Array()
	var anchor := start
	for i in range(1, cells.size()):
		if not _clear_line(anchor, cells[i]):
			anchor = cells[i - 1]
			points.append(_on_ground(anchor))
	var end_cell := _cell_of(to)
	points.append(to if end_cell == goal else _on_ground(goal))
	return points


func _clear_line(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, steps):
		var at := Vector2(a).lerp(Vector2(b), float(i) / steps)
		if _grid.is_point_solid(Vector2i(roundi(at.x), roundi(at.y))):
			return false
	return true


func _nearest_open(cell: Vector2i) -> Vector2i:
	cell = cell.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	if not _grid.is_point_solid(cell):
		return cell
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for dy in range(-REACH, REACH + 1):
		for dx in range(-REACH, REACH + 1):
			var near := cell + Vector2i(dx, dy)
			var distance := float(dx * dx + dy * dy)
			if distance < best_distance and _grid.is_in_boundsv(near) and not _grid.is_point_solid(near):
				best = near
				best_distance = distance
	return best


func _on_ground(cell: Vector2i) -> Vector3:
	var at := _centre(cell)
	return Vector3(at.x, _heights[_index(cell)], at.y)


func _cell_of(point: Vector3) -> Vector2i:
	return Vector2i(((Vector2(point.x, point.z) - _area.position) / _cell).floor())


func _centre(cell: Vector2i) -> Vector2:
	return _area.position + (Vector2(cell) + Vector2(0.5, 0.5)) * _cell


func _index(cell: Vector2i) -> int:
	cell = cell.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	return cell.y * _grid.region.size.x + cell.x
