extends Node3D

## One of the townsfolk: rests or strolls near home, glances up when Khem comes
## close, and turns to him for as long as a conversation lasts.

@export var display_name: String = "Dr. Sorn"
@export var model_path: String = "res://assets/characters/dr_sorn/dr_sorn.glb"
@export var anims_path: String = "res://assets/characters/dr_sorn/dr_sorn_animations.tres"
@export var prompt: String = "Talk"
@export var face_yaw_deg: float = 180.0
@export var height_m: float = 1.78
@export var tint: Color = Color.WHITE
@export_multiline var lines: PackedStringArray = []
## What this person does while nobody talks to them.
@export var rest_clip: String = "ual1_Idle"

@export var npc_id: String = ""
@export var affinity_threshold: int = 3
@export_multiline var friend_lines: PackedStringArray = []
@export var contact_name: String = ""
@export var contact_title: String = ""
@export_multiline var contact_line: String = ""

@export var wander: bool = false
@export var wander_radius: float = 4.0
@export var walk_speed: float = 1.1

const VISIT := 40.0
const BRISK := 1.7

var _rig: ActorRig
var _walker: Walker
var _home: Vector3
var _home_yaw := 0.0
var _partner: Node3D
var _rest := 0.0
var _staged := false
## Who called this person over, and how long they stay.
var _host: Node3D
var _visit := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("npc")
	rotation.y = deg_to_rad(face_yaw_deg + 180.0)
	_home = global_position
	_home_yaw = global_rotation.y
	_rig = ActorRig.spawn(self, model_path, anims_path, height_m, tint)
	if _rig == null:
		return
	_rig.play(rest_clip)
	_walker = Walker.new(self, _rig)
	_rest = randf_range(1.0, 5.0)
	add_child(_solid_body())
	_notice_player.call_deferred()


## A capsule, so Khem walks around people rather than through them.
func _solid_body() -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.collision_layer = GroundNav.PEOPLE_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.86
	body.add_child(shape)
	return body


func _notice_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		_rig.look_at_visitor(player)
		_walker.give_way_to = player


func _process(delta: float) -> void:
	if _rig == null or _staged:
		return
	if _partner:
		_walker.step(delta, 0.0)
		_walker.turn_toward(_partner.global_position, delta)
		if _walker.speed < RigMotion.STILL:
			_rig.play("ual1_Idle_Talking")
		return
	if _walker.is_walking():
		if _walker.step(delta, BRISK if _host else walk_speed):
			_rest = randf_range(3.0, 8.0)
			_rig.play("ual1_Idle_LookAround" if randf() < 0.35 else rest_clip)
		return
	if _host:
		_visit -= delta
		_walker.turn_toward(_host.global_position, delta)
		if _visit <= 0.0:
			_host = null
			_walker.go(_home)
		return
	_rest -= delta
	if not wander:
		_walker.turn_to(_home_yaw, delta)
	elif _rest <= 0.0:
		_rest = 2.0
		var spot := GroundNav.stroll_point(_home, wander_radius)
		if GroundNav.current and spot.is_finite():
			_walker.go(spot)


## Khem called and asked. Walks over, waits a while and goes home again.
func come_over() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var spot := GroundNav.stroll_point(player.global_position, 2.2)
	if spot.is_finite() and _walker.go(spot):
		_host = player
		_visit = VISIT


## For staged scenes: stands exactly here, facing this way, until sent home.
func stand_at(spot: Vector3, yaw_deg: float) -> void:
	_walker.halt()
	_staged = true
	global_position = spot
	global_rotation.y = deg_to_rad(yaw_deg)
	_rig.play("ual1_Idle")


func go_home() -> void:
	_staged = false
	global_position = _home
	global_rotation.y = _home_yaw


func get_prompt() -> String:
	return prompt


func interact(player: Node) -> void:
	if _partner:
		return
	_walker.halt()
	_partner = player as Node3D
	var scripted := Story.has_scene(npc_id)
	await Story.converse(npc_id, display_name, friend_lines if GameManager.is_friend(npc_id) else lines)
	if not scripted:
		_grow_closer()
	_partner = null
	_rest = 2.0
	_rig.play(rest_clip)


## Each chat brings the two closer. On the last step this person becomes a
## friend, which adds the phone contact and opens their favour.
func _grow_closer() -> void:
	if friend_lines.is_empty() or GameManager.is_friend(npc_id):
		return
	var hud := get_tree().get_first_node_in_group("hud")
	var level := GameManager.add_affinity(npc_id)
	if level < affinity_threshold:
		hud.show_toast("%s trusts you a little more (%d/%d)" % [display_name, level, affinity_threshold], Color(1.0, 0.7, 0.85))
		return
	GameManager.befriend(npc_id)
	GameManager.add_contact(npc_id, contact_name, contact_title, contact_line)
	if Story.can_offer(npc_id):
		await Story.play(StoryTable.SIDE[npc_id]["offer"], {}, npc_id, display_name)
		Story.start_side(npc_id)
