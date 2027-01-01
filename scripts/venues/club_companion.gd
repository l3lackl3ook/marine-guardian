extends Node3D

## A guest invited to the VIP table: walks in through the door, sits down on
## the sofa and stays for the evening.

var model_path: String = ""
var anims_path: String = ""
var tint: Color = Color.WHITE
var speed: float = 1.15
## Way in, then the middle of the cushion, all in the club's own space.
var way_in: Array[Vector3] = []
var seat: Vector3 = Vector3.ZERO
var seat_yaw := 0.0

var _rig: ActorRig
var _walker: Walker
var _seated := false
var _chat := 0.0


func _ready() -> void:
	_rig = ActorRig.spawn(self, model_path, anims_path, 1.72, tint)
	if _rig == null:
		return
	_walker = Walker.new(self, _rig)
	var club := get_parent() as Node3D
	seat_yaw += club.global_rotation.y
	var points: Array[Vector3] = []
	for point in way_in:
		points.append(club.to_global(point))
	points.append(_rig.stand_point_for(club.to_global(seat), seat_yaw))
	_walker.follow(points)
	_rig.look_at_visitor(get_tree().get_first_node_in_group("player") as Node3D, 6.0)


func _process(delta: float) -> void:
	if _rig == null:
		return
	if not _seated:
		if not _walker.step(delta, speed):
			return
		_walker.turn_to(seat_yaw, delta)
		if absf(angle_difference(global_rotation.y, seat_yaw)) < 0.06:
			_seated = true
			_rig.sit(seat.y)
		return
	_chat -= delta
	if _chat <= 0.0:
		_chat = randf_range(4.0, 9.0)
		_rig.play("ual1_Sitting_Talking" if randf() < 0.5 else RigMotion.SIT)
