extends Node3D

## A researcher at work: sits at the desk, rolls back to get up, does a job at
## their own station, joins the team at the table, and can be asked along as
## Khem's dive buddy ("companion") or gives the briefing ("sorn").

enum State { SEATED, ROLLING, RISING, WALKING, SETTLING, WORKING }

@export var npc_kind: String = "companion"
@export var companion_id: String = ""
@export var display_name: String = "Coworker"
@export var model_path: String = ""
@export var anims_path: String = ""
@export var prompt: String = "Talk"

var npc_id: String:
	get: return "sorn" if npc_kind == "sorn" else companion_id
var desk: RollingChair
var table: RollingChair
var station := Vector3.INF
var station_yaw_deg := 0.0
var station_clip := "ual1_Idle_LookAround"
var walk_speed := 1.15

var lines: PackedStringArray = PackedStringArray()

var _rig: ActorRig
var _walker: Walker
var _state := State.SEATED
var _seat: RollingChair
var _left := 0.0
var _meeting := false
var _speaking := false
var _joining := false
var _partner: Node3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("lab_npc")
	add_to_group("npc")
	add_to_group("map_marker")
	set_meta("map_color", Color(0.4, 0.95, 0.8) if npc_kind == "companion" else Color(0.3, 0.9, 1.0))
	_rig = ActorRig.spawn(self, model_path, anims_path)
	if _rig == null:
		return
	_walker = Walker.new(self, _rig)
	_seat = desk
	rotation.y = desk.rotation.y
	_rig.sit(desk.top)
	_ride_chair()
	_left = randf_range(5.0, 16.0)
	GameManager.companion_changed.connect(_on_companion_changed)
	if npc_kind == "companion" and GameManager.active_companion == companion_id:
		_leave_the_lab()
	_notice_player.call_deferred()


func _notice_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		_rig.look_at_visitor(player, 3.5)
		_walker.give_way_to = player


func _ride_chair() -> void:
	global_position = _rig.stand_point_for(_seat.global_position, _seat.global_rotation.y)


func _process(delta: float) -> void:
	if _rig == null or not visible:
		return
	_left -= delta
	match _state:
		State.SEATED:
			_ride_chair()
			if not _partner:
				_rig.play("ual1_Sitting_Talking" if _speaking else "ual1_Sitting_Idle")
			if not _partner and _wants_to_get_up():
				_enter(State.ROLLING, RollingChair.TIME)
				_seat.roll(true)
		State.ROLLING:
			_ride_chair()
			if _left <= 0.0:
				_enter(State.RISING, 0.6)
				_rig.stand()
		State.RISING:
			if _left <= 0.0:
				if _joining:
					_leave_the_lab()
				else:
					_set_off()
		State.WALKING:
			if _walker.step(delta, 0.0 if _partner else walk_speed):
				if _seat:
					_enter(State.SETTLING, 2.0)
				else:
					_enter(State.WORKING, randf_range(9.0, 16.0))
			if _partner:
				_walker.turn_toward(_partner.global_position, delta)
		State.SETTLING:
			_walker.turn_to(_seat.global_rotation.y, delta)
			var spot := _rig.stand_point_for(_seat.global_position, _seat.global_rotation.y)
			global_position = global_position.lerp(spot, 1.0 - exp(-6.0 * delta))
			if absf(angle_difference(global_rotation.y, _seat.global_rotation.y)) < 0.08 or _left <= 0.0:
				_rig.sit(_seat.top)
				_seat.roll(false)
				_enter(State.SEATED, randf_range(14.0, 26.0))
		State.WORKING:
			if _partner:
				_walker.turn_toward(_partner.global_position, delta)
				_rig.play("ual1_Idle_Talking")
				return
			_walker.turn_to(deg_to_rad(station_yaw_deg), delta)
			_rig.play(station_clip)
			if _left <= 0.0 or _meeting or _joining:
				_enter(State.RISING, 0.0)


func _enter(state: State, seconds: float) -> void:
	_state = state
	_left = seconds


func _wants_to_get_up() -> bool:
	if _joining:
		return true
	if table:
		if _meeting:
			return _seat != table
		if _seat == table:
			return true
	return _left <= 0.0 and station.is_finite()


## Work alternates between desk and station; a meeting overrides both.
func _set_off() -> void:
	var from_desk := _seat == desk
	_seat = table if _meeting and table else (null if from_desk and station.is_finite() else desk)
	var goal := station
	if _seat:
		goal = _rig.stand_point_for(_seat.global_position + _seat.global_basis.z * (0.0 if _is_out(_seat) else RollingChair.PULL), _seat.global_rotation.y)
		if not _is_out(_seat):
			_seat.roll(true)
	_walker.go(goal)
	_enter(State.WALKING, 0.0)


func _is_out(chair: RollingChair) -> bool:
	return chair.position.distance_to(chair._tucked) > 0.1


func set_meeting(on: bool) -> void:
	_meeting = on and table != null
	_speaking = false


## The interior passes the word around the table.
func set_speaking(on: bool) -> void:
	_speaking = on and _seat == table and _state == State.SEATED


func get_prompt() -> String:
	if npc_kind == "companion" and Story.past("meet_sorn"):
		return "Ask %s to be your dive buddy" % display_name
	return prompt


func interact(player: Node) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if _partner or hud == null or not _state in [State.SEATED, State.WALKING, State.WORKING]:
		return
	_partner = player as Node3D
	_walker.halt()
	if _state == State.SEATED:
		_rig.play("ual1_Sitting_Talking")
	if npc_kind == "companion":
		await Story.play(Array(_buddy_words()), {}, companion_id, display_name)
		_partner = null
		if Story.past("meet_sorn"):
			_joining = true
			GameManager.set_companion(companion_id)
	else:
		await Story.converse("sorn", display_name, lines)
		_partner = null
		_left = maxf(_left, 6.0)
	if _state == State.WALKING:
		_enter(State.RISING, 0.2)


func _buddy_words() -> PackedStringArray:
	if not Story.past("meet_sorn"):
		return PackedStringArray(["Welcome! Dr. Sorn is waiting for you in his office, at the back on the right.", "Talk to him first. I'm not going anywhere."])
	var info: Dictionary = GameManager.COMPANIONS.get(companion_id, {})
	return PackedStringArray([
		"You want me along? Nobody should dive alone. Give me a second to get up.",
		"%s. %s" % [info.get("role", ""), info.get("perk", "")],
	])


func _on_companion_changed(id: String) -> void:
	if npc_kind != "companion":
		return
	if id != companion_id and not visible:
		_come_back()


func _leave_the_lab() -> void:
	_joining = false
	visible = false
	remove_from_group("interactable")
	get_parent().call_deferred("bring_companion", global_transform)


func _come_back() -> void:
	visible = true
	add_to_group("interactable")
	for follower in get_tree().get_nodes_in_group("companion_follower"):
		if follower.companion_id == companion_id:
			global_transform = follower.global_transform
			follower.queue_free()
	_seat = null
	_enter(State.RISING, 0.0)
