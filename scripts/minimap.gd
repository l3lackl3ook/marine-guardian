extends Control

## A lightweight heading-up minimap. Draws the player at center and any node in
## the "map_marker" group as a colored dot (color from its "map_color" meta),
## clamped to the map edge when off-range.

@export var map_radius_px: float = 82.0
@export var world_view_radius: float = 60.0

var _player: Node3D = null


func _ready() -> void:
	custom_minimum_size = Vector2(184, 184)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(_delta: float) -> void:
	queue_redraw()


func _get_player() -> Node3D:
	# Prefer the active avatar (on-foot Khem OR the boat) so the map follows
	# whatever the camera is tracking.
	if is_instance_valid(GameManager.active_avatar):
		return GameManager.active_avatar
	if is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player


func _draw() -> void:
	var center := size * 0.5
	# Background disc + ring
	draw_circle(center, map_radius_px + 6.0, Color(0.04, 0.16, 0.22, 0.55))
	draw_arc(center, map_radius_px + 6.0, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)

	var player := _get_player()
	var cam := get_viewport().get_camera_3d()
	if player == null or cam == null:
		return

	var right := cam.global_transform.basis.x
	var fwd := -cam.global_transform.basis.z
	right.y = 0.0
	fwd.y = 0.0
	if right.length() < 0.01 or fwd.length() < 0.01:
		return
	right = right.normalized()
	fwd = fwd.normalized()

	var sc := map_radius_px / world_view_radius
	for obj in get_tree().get_nodes_in_group("map_marker"):
		var n := obj as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var delta: Vector3 = n.global_position - player.global_position
		delta.y = 0.0
		var lr := delta.dot(right)
		var lf := delta.dot(fwd)
		var p := Vector2(lr * sc, -lf * sc)
		var clamped := false
		if p.length() > map_radius_px:
			p = p.normalized() * map_radius_px
			clamped = true
		var col: Color = Color(1, 1, 1)
		if n.has_meta("map_color"):
			col = n.get_meta("map_color")
		var r := 4.0 if clamped else 6.0
		draw_circle(center + p, r, col)
		draw_arc(center + p, r, 0, TAU, 12, Color(0, 0, 0, 0.5), 1.5, true)

	# Player arrow (always points up = heading)
	var a := center + Vector2(0, -9)
	var b := center + Vector2(-6, 6)
	var c := center + Vector2(6, 6)
	draw_colored_polygon(PackedVector2Array([a, b, c]), Color(1.0, 0.95, 0.5))
	draw_arc(center, 3.0, 0, TAU, 10, Color(1, 1, 1, 0.8), 2.0, true)
