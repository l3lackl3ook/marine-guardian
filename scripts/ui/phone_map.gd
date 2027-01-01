class_name PhoneMap
extends Control

## Banhad Bay from above, north at the top. Land and water keep their real
## proportions, so a distance on the map is a distance in the bay.

## What the map shows: the middle, and how many metres fit across it.
const VIEWS := {"Town": [Vector2(1.0, -17.0), 112.0], "Whole bay": [Vector2(0.0, 40.0), 150.0]}
const SEA := Color(0.42, 0.74, 0.82)
const SHALLOWS := Color(0.60, 0.86, 0.87)
const SAND := Color(0.95, 0.89, 0.74)
const GREEN := Color(0.72, 0.82, 0.58)
const PATH := Color(0.99, 0.97, 0.92)
const INK := Color(0.12, 0.22, 0.27)
const ROOF := Color(0.80, 0.52, 0.38)
const LAND := Rect2(-66.0, -74.0, 132.0, 80.0)
const HOUSES: Array[Vector2] = [Vector2(-20, -36), Vector2(20, -36), Vector2(-35, -35), Vector2(35, -35), Vector2(-50, -42), Vector2(50, -44)]
const ISLETS: Array[Vector2] = [Vector2(-80, 95), Vector2(95, 75), Vector2(60, 135), Vector2(-115, 45), Vector2(-55, 150)]
const ROADS := [
	[Vector2(-62, -10), Vector2(62, -10)], [Vector2(0, -12), Vector2(0, -40)], [Vector2(-42, -10), Vector2(-42, -2)],
	[Vector2(48, -10), Vector2(48, -20)], [Vector2(-35, -10), Vector2(-35, -50)], [Vector2(35, -10), Vector2(35, -50)],
]
## Name, middle, size, colour, and the side its name goes on (-1 above).
const PLACES := [
	["Research Center", Vector2(0, -47), Vector2(22, 13), Color(0.90, 0.95, 0.96), -1],
	["Dive Shop", Vector2(-26, -8), Vector2(11, 9), Color(0.55, 0.78, 0.80), -1],
	["Boats", Vector2(31, 0), Vector2(11, 9), Color(0.62, 0.70, 0.82), 1],
	["Market", Vector2(13, -3), Vector2(9, 7), Color(0.92, 0.62, 0.50), -1],
	["Beach Bar", Vector2(-19, 1), Vector2(9, 7), Color(0.88, 0.74, 0.50), 1],
	["Neon Club", Vector2(-42, -2), Vector2(14, 10), Color(0.66, 0.56, 0.78), 1],
	["Banhad Club", Vector2(48, -20), Vector2(14, 11), Color(0.66, 0.56, 0.78), -1],
	["Restaurant", Vector2(-44, -56), Vector2(13, 11), Color(0.88, 0.74, 0.50), -1],
	["Music", Vector2(46, -56), Vector2(12, 10), Color(0.62, 0.70, 0.82), -1],
]
## Khem's place on this map while he is in a scene of its own.
const ELSEWHERE := {GameManager.SCENE_INTERIOR: Vector2(0, -47), GameManager.SCENE_REEF: Vector2(24, 128)}


var view := "Town"


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _at(world: Vector2) -> Vector2:
	return size * 0.5 + (world - VIEWS[view][0]) * _scale()


func _scale() -> float:
	return size.x / VIEWS[view][1]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	var beach := Rect2(_at(LAND.position), LAND.size * _scale())
	draw_rect(beach.grow_individual(0, 0, 0, 16.0 * _scale()), SHALLOWS)
	for islet in ISLETS:
		draw_circle(_at(islet), 13.0 * _scale(), SHALLOWS)
		draw_circle(_at(islet), 8.0 * _scale(), SAND)
		draw_circle(_at(islet), 5.5 * _scale(), GREEN)
	draw_rect(beach, SAND)
	draw_rect(Rect2(_at(LAND.position), Vector2(LAND.size.x, 62.0) * _scale()), GREEN)
	for road: Array in ROADS:
		draw_line(_at(road[0]), _at(road[1]), PATH, 4.0 * _scale())
	for house in HOUSES:
		_block(house, Vector2(7, 7), ROOF)
	draw_line(_at(Vector2(3, 2)), _at(Vector2(3, 33)), Color(0.66, 0.46, 0.28), 3.4 * _scale())
	for place: Array in PLACES:
		_block(place[1], place[2], place[3])
	if view == "Town":
		for place: Array in PLACES:
			_name(place[0], place[1] + Vector2(0, place[2].y * 0.5 * place[4]), place[4] < 0)
	_pin(Vector2(3, 95), "Buoy", Color(0.95, 0.50, 0.20))
	if Story.past("chart"):
		_pin(Vector2(24, 128), "Rung Arun" if Story.past("owner") else "Wreck", Color(0.96, 0.78, 0.20))
	_draw_goals()
	_draw_khem()


func _block(at: Vector2, metres: Vector2, colour: Color) -> void:
	var on_map := Rect2(_at(at - metres * 0.5), metres * _scale())
	draw_rect(Rect2(on_map.position + Vector2(2, 3), on_map.size), Color(0.2, 0.2, 0.15, 0.25))
	draw_rect(on_map, colour)
	draw_rect(on_map, colour.darkened(0.25), false, 1.5)


func _name(words: String, beside: Vector2, above := false) -> void:
	var wide := UIKit.TITLE.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var from := _at(beside) + Vector2(-wide * 0.5, -6.0 if above else 20.0)
	from.x = clampf(from.x, 6.0, size.x - wide - 6.0)
	draw_string_outline(UIKit.TITLE, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Color(1, 1, 1, 0.9))
	draw_string(UIKit.TITLE, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK)


func _pin(at: Vector2, words: String, colour: Color) -> void:
	draw_circle(_at(at), 7.0, UIKit.TEXT)
	draw_circle(_at(at), 5.0, colour)
	_name(words, at + Vector2(0, 2.0))


func _draw_goals() -> void:
	if get_tree().current_scene.scene_file_path != GameManager.SCENE_HUB:
		return
	var beat := fmod(Time.get_ticks_msec() * 0.001, 1.6) / 1.6
	for mark in get_tree().get_nodes_in_group("map_marker"):
		if mark.has_meta("map_goal"):
			var at := _at(Vector2(mark.global_position.x, mark.global_position.z))
			draw_arc(at, lerpf(8.0, 22.0, beat), 0.0, TAU, 28, Color(UIKit.GOLD, 1.0 - beat), 3.0, true)
			draw_circle(at, 8.0, UIKit.TEXT)
			draw_circle(at, 6.0, UIKit.GOLD)


func _draw_khem() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var here: Vector2 = ELSEWHERE.get(get_tree().current_scene.scene_file_path,
		Vector2(player.global_position.x, player.global_position.z))
	var yaw: float = player.camera_rotation.x
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var aside := Vector2(-ahead.y, ahead.x)
	var at := _at(here)
	draw_colored_polygon(PackedVector2Array([at + ahead * 34.0 + aside * 15.0, at + ahead * 34.0 - aside * 15.0, at]), Color(0.16, 0.45, 0.95, 0.30))
	draw_circle(at, 10.0, UIKit.TEXT)
	draw_circle(at, 7.5, Color(0.16, 0.45, 0.95))
