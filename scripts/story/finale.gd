class_name Finale
extends Node3D

## The last evening. Everybody stands on the pier, the whole bay glows, and the
## turtle comes by. Then the credits, and the bay is the player's to explore.

const PLACES := {
	"fisher": [Vector3(3.0, 0.05, 27.4), 180.0], "sorn": [Vector3(1.9, 0.05, 25.8), 150.0],
	"aunty": [Vector3(4.1, 0.05, 25.6), 200.0], "bartender": [Vector3(2.1, 0.05, 23.4), 165.0],
	"boatman": [Vector3(4.2, 0.05, 23.2), 205.0], "diver": [Vector3(3.2, 0.05, 22.4), 180.0],
	"tourist": [Vector3(1.9, 0.05, 21.4), 160.0], "pirate": [Vector3(4.1, 0.05, 20.9), 200.0],
	"chef": [Vector3(3.0, 0.05, 20.2), 180.0],
}
const KHEM := Vector3(3.9, 0.05, 28.7)
const BUDDY := Vector3(2.0, 0.05, 28.9)

var _world: Node3D
var _hud: Node
var _player: Node3D
var _camera: Camera3D
var _drift: Tween
var _sorn: ActorRig
var _turtle: Node3D


static func play_in(world: Node3D, hud: Node, player: Node3D) -> void:
	var finale := Finale.new()
	finale._world = world
	finale._hud = hud
	finale._player = player
	world.add_child(finale)
	await finale._run()
	finale.queue_free()


func _run() -> void:
	_player.talking = true
	await _hud.fade_over(_set_the_stage, 0.8)
	await _say("opening")
	_shoot(Vector3(5.6, 1.9, 30.6), Vector3(2.9, 1.25, 26.6), Vector3(0.9, 0.0, 0.5))
	await _say("ravi")
	_shoot(Vector3(0.3, 1.8, 28.6), Vector3(2.2, 1.35, 25.7), Vector3(0.0, 0.0, 0.7))
	await _say("count")
	_send_the_turtle()
	_shoot(Vector3(3.4, 2.7, 29.6), Vector3(0.2, -0.3, 38.0), Vector3(-0.4, 0.2, 0.0))
	await get_tree().create_timer(2.4).timeout
	await _say("turtle")
	_shoot(Vector3(3.0, 3.4, 17.0), Vector3(3.0, 0.9, 60.0), Vector3(0.0, 3.2, 0.0), 16.0)
	await _say("closing")
	await _credits()
	await _hud.fade_over(_put_everything_back, 0.6)
	_player.talking = false
	Story.report("finale")


func _say(part: String) -> void:
	await Story.play(StoryTable.FINALE[part])


func _set_the_stage() -> void:
	GameManager.day += 28
	GameManager.skip_to(20.2)
	GameManager.clock_running = false
	for person in get_tree().get_nodes_in_group("npc"):
		var id := str(person.get("npc_id"))
		if PLACES.has(id):
			person.stand_at(PLACES[id][0], PLACES[id][1])
	_sorn = ActorRig.spawn(self, "res://assets/characters/dr_sorn/dr_sorn.glb", "res://assets/characters/dr_sorn/dr_sorn_animations.tres")
	_sorn.global_position = PLACES["sorn"][0]
	_sorn.rotation_degrees.y = PLACES["sorn"][1]
	_sorn.play("ual1_Idle")
	_player.global_position = KHEM
	_player.velocity = Vector3.ZERO
	_player.face(deg_to_rad(20.0))
	for buddy in get_tree().get_nodes_in_group("companion_follower"):
		buddy.global_position = BUDDY
		buddy.rotation.y = deg_to_rad(-10.0)
	_world.light_up_the_bay(true)
	_hud.visible = true
	_hud.set_chrome(false)
	_camera = Camera3D.new()
	_camera.fov = 46.0
	add_child(_camera)
	_shoot(Vector3(3.0, 5.5, 6.0), Vector3(3.0, 0.5, 34.0), Vector3(0.0, -0.8, 3.0), 9.0)
	_camera.make_current()


## Places the camera and lets it drift, so a shot never stands quite still.
func _shoot(from: Vector3, to: Vector3, drift: Vector3, seconds := 14.0) -> void:
	if _drift:
		_drift.kill()
	_camera.global_position = from
	_camera.look_at(to)
	if Settings.reduced_motion:
		return
	_drift = create_tween()
	_drift.tween_property(_camera, "global_position", from + drift, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _send_the_turtle() -> void:
	_turtle = Node3D.new()
	_turtle.set_script(load("res://scripts/fish.gd"))
	_turtle.species_id = "seaturtle"
	add_child(_turtle)
	_turtle.set_process(false)
	_turtle.global_position = Vector3(9.5, -0.62, 37.5)
	_turtle.rotation.y = PI * 0.5
	var path := create_tween()
	path.tween_property(_turtle, "global_position", Vector3(-9.0, -0.58, 36.0), 26.0)


func _credits() -> void:
	var sheet := ColorRect.new()
	sheet.color = Color(0.02, 0.06, 0.09, 0.0)
	_hud.root.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var words := Label.new()
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	words.modulate.a = 0.0
	sheet.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.offset_left = 260
	words.offset_right = -260
	var dim := create_tween()
	dim.tween_property(sheet, "color:a", 0.62, 1.2)
	await dim.finished
	var pages: Array = StoryTable.FINALE["credits"]
	for i in pages.size():
		words.text = pages[i]
		words.add_theme_font_size_override("font_size", 92 if i == 0 else 40)
		var page := create_tween()
		page.tween_property(words, "modulate:a", 1.0, 0.7)
		page.tween_interval(2.6 if i == 0 else 3.6)
		page.tween_property(words, "modulate:a", 0.0, 0.6)
		await page.finished
	sheet.queue_free()


func _put_everything_back() -> void:
	GameManager.clock_running = true
	GameManager.skip_to(8.0)
	for person in get_tree().get_nodes_in_group("npc"):
		if PLACES.has(str(person.get("npc_id"))):
			person.go_home()
	_world.light_up_the_bay(false)
	_hud.set_chrome(true)
	_camera.clear_current()
	_player.camera.make_current()
