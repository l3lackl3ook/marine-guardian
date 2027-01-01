extends Node3D

## A background person who keeps doing one thing: a dancer on the floor, a cook
## at the pass, a musician listening to his friend.

@export var model_path: String = ""
@export var anims_path: String = ""
@export var clip: String = "ual1_Dance"
@export var face_yaw_deg: float = 180.0
@export var height_m: float = 1.74
@export var tint: Color = Color.WHITE

var rig: ActorRig


func _ready() -> void:
	rotation.y = deg_to_rad(face_yaw_deg + 180.0)
	rig = ActorRig.spawn(self, model_path, anims_path, height_m, tint)
	if rig:
		rig.play(clip, randf_range(0.92, 1.06))
		if clip != "ual1_Dance":
			_notice_player.call_deferred()


func _notice_player() -> void:
	rig.look_at_visitor(get_tree().get_first_node_in_group("player") as Node3D)
