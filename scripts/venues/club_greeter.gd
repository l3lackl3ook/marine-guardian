extends Node3D

## A singer from the club, out front to welcome people. Invited to the table,
## she walks in and takes a seat.

@export var display_name: String = "Hostess"
@export var model_path: String = "res://assets/characters/club_dancer_f/club_dancer_f.glb"
@export var anims_path: String = "res://assets/characters/club_dancer_f/club_dancer_f_animations.tres"
@export var face_yaw_deg: float = 180.0
@export var tint: Color = Color.WHITE

var club: Node = null
var seat_index := 0

var _rig: ActorRig
var _mood := 0.0


func _ready() -> void:
	add_to_group("interactable")
	rotation.y = deg_to_rad(face_yaw_deg + 180.0)
	_rig = ActorRig.spawn(self, model_path, anims_path, 1.72, tint)
	_notice_player.call_deferred()


func _notice_player() -> void:
	_rig.look_at_visitor(get_tree().get_first_node_in_group("player") as Node3D, 6.0)


func _process(delta: float) -> void:
	_mood -= delta
	if _mood <= 0.0 and _rig:
		_mood = randf_range(4.0, 8.0)
		_rig.play(["ual1_Idle", "ual1_Idle_Talking", "ual1_Idle", "ual1_Dance"].pick_random())


func get_prompt() -> String:
	return "Invite %s to sing at your table" % display_name


func interact(_player: Node) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.show_toast("%s will meet you at the table." % display_name, Color(1.0, 0.7, 0.88))
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -6.0)
	club.spawn_companion(self, seat_index)
	queue_free()
