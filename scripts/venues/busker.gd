extends Node3D

## A street musician. Plays a set on his chair, then gets up for a break and
## leaves the guitar leaning there. Talk to him any time.

const SET := Vector2(24.0, 40.0)
const BREAK := Vector2(9.0, 15.0)
const CHAIR_TOP := 0.48

@export var display_name: String = "Busker"
@export var model_path: String = "res://assets/characters/street_musician/street_musician.glb"
@export var anims_path: String = "res://assets/characters/street_musician/street_musician_animations.tres"
@export var face_yaw_deg: float = 180.0
@export var tint: Color = Color.WHITE
@export var npc_id: String = ""
@export_multiline var lines: PackedStringArray = []
@export var music_path: String = "res://assets/audio/music/music_guitar_guitar_chill.mp3"

var _rig: ActorRig
var _guitar: GuitarHold
var _resting_guitar: Node3D
var _audio: AudioStreamPlayer3D
var _playing := true
var _left := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("npc")
	rotation.y = deg_to_rad(face_yaw_deg + 180.0)
	_rig = ActorRig.spawn(self, model_path, anims_path, 1.78, tint)
	if _rig == null:
		return
	var hips := _rig.motion.seat_hips
	VenueUtils.sit_chair(self, Vector3(hips.x, CHAIR_TOP, hips.z))
	_guitar = GuitarHold.give(self, _rig.skeleton, hips)
	_resting_guitar = _lean_guitar(hips)
	if ResourceLoader.exists(music_path):
		_audio = AudioStreamPlayer3D.new()
		_audio.stream = load(music_path)
		_audio.unit_size = 6.0
		_audio.max_distance = 26.0
		_audio.volume_db = -8.0
		_audio.bus = &"Music"
		add_child(_audio)
	_perform(true)
	_notice_player.call_deferred()


func _lean_guitar(hips: Vector3) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = Vector3(hips.x + 0.42, 0.40, hips.z + 0.1)
	holder.rotation = Vector3(deg_to_rad(-12.0), PI, 0.0)
	if ResourceLoader.exists(GuitarHold.MODEL):
		holder.add_child((load(GuitarHold.MODEL) as PackedScene).instantiate())
	return holder


func _notice_player() -> void:
	_rig.look_at_visitor(get_tree().get_first_node_in_group("player") as Node3D)


func _perform(on: bool) -> void:
	_playing = on
	_left = randf_range(SET.x, SET.y) if on else randf_range(BREAK.x, BREAK.y)
	_guitar.set_playing(on)
	_resting_guitar.visible = not on
	if on:
		_rig.sit(CHAIR_TOP)
	else:
		_rig.stand("ual1_Idle_LookAround")
	if _audio:
		if on:
			_audio.play()
		else:
			_audio.stop()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0 and _rig:
		_perform(not _playing)


func get_prompt() -> String:
	return "Talk to %s" % display_name


func interact(_player: Node) -> void:
	Story.converse(npc_id, display_name, lines)
