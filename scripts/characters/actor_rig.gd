class_name ActorRig
extends Node3D

## One rigged person as the town uses them: the grounded model, its clips and a
## few verbs. Turn the node that owns the rig, never `model`, because the import
## bakes the half turn that makes every model face -Z.

const FADE := 0.25
## Distance between the hip joint and the surface a person sits on.
const FLESH := 0.11

var model: Node3D
var skeleton: Skeleton3D
var motion: RigMotion
var feet: FootPlacer

var _player: AnimationPlayer
var _clip := ""
var _sit: SitModifier
var _gaze: GazeModifier


static func spawn(parent: Node3D, model_path: String, clips_path: String, height := 1.78, tint := Color.WHITE) -> ActorRig:
	if not ResourceLoader.exists(model_path):
		push_error("Missing character model %s" % model_path)
		return null
	var rig := ActorRig.new()
	rig.name = "Rig"
	parent.add_child(rig)
	rig._build(model_path, clips_path, height, tint)
	return rig


func _build(model_path: String, clips_path: String, height: float, tint: Color) -> void:
	model = (load(model_path) as PackedScene).instantiate()
	add_child(model)
	ModelUtils.setup_character_for_movement(model, height)
	if tint != Color.WHITE:
		ModelUtils.apply_tint(model, tint)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_player = AnimationPlayer.new()
	model.add_child(_player)
	_player.add_animation_library("", (load(clips_path) as AnimationLibrary).duplicate())
	ModelUtils.set_animation_loops(_player)
	motion = RigMotion.of(_player, skeleton, self, "%s@%.2f" % [model_path, height])
	feet = FootPlacer.on(skeleton, self)
	feet.stepped.connect(_on_stepped)
	play("ual1_Idle")


func has_clip(clip: String) -> bool:
	return _player.has_animation(clip)


## Lets a rig use a clip that only another member of the cast was given.
func borrow(clip: String, clips_path: String) -> void:
	if has_clip(clip) or not ResourceLoader.exists(clips_path):
		return
	var source := load(clips_path) as AnimationLibrary
	if source.has_animation(clip):
		var copy: Animation = source.get_animation(clip).duplicate()
		copy.loop_mode = Animation.LOOP_LINEAR
		_player.get_animation_library("").add_animation(clip, copy)


func play(clip: String, rate := 1.0, fade := FADE) -> void:
	_player.speed_scale = rate
	if clip == _clip or not has_clip(clip):
		return
	_player.play(clip, fade if _clip != "" else 0.0)
	# People who share a clip must not nod in step.
	if _clip == "":
		_player.advance(randf() * _player.get_animation(clip).length)
	_clip = clip


func move(speed: float) -> void:
	if speed < RigMotion.STILL:
		play("ual1_Idle")
		return
	var clip := motion.clip_for(speed)
	play(clip, motion.rate_for(clip, speed))


func bone_position(bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func add_modifier(modifier: SkeletonModifier3D) -> void:
	skeleton.add_child(modifier)


## Where to stand, facing `yaw`, so that sitting down lands on `seat`.
func stand_point_for(seat: Vector3, yaw: float) -> Vector3:
	var hips := motion.seat_hips
	return seat - Basis(Vector3.UP, yaw) * Vector3(hips.x, seat.y, hips.z)


## Sits on a surface `top` metres above the floor.
func sit(top: float, clip := RigMotion.SIT) -> void:
	if _sit == null:
		_sit = SitModifier.new()
		_sit.influence = 0.0
		add_modifier(_sit)
	_sit.lift = top + FLESH - motion.seat_hips.y
	feet.standing = false
	_blend(_sit, 1.0)
	play(clip, 1.0, 0.45)


func stand(clip := "ual1_Idle") -> void:
	feet.standing = true
	if _sit:
		_blend(_sit, 0.0)
	play(clip, 1.0, 0.45)


func look_at_visitor(visitor: Node3D, notice := 4.5) -> void:
	if _gaze == null:
		_gaze = GazeModifier.new()
		add_modifier(_gaze)
	_gaze.target = visitor
	_gaze.notice = notice


## His weight against the way he moves, see `WalkMotion.tilt`.
func lean(speed: float, spun: float, push: float, delta: float) -> void:
	rotation = rotation.lerp(WalkMotion.tilt(speed, spun, push), 1.0 - exp(-WalkMotion.LEANS * delta))


func _on_stepped(left: bool, at: Vector3, normal: Vector3, on: Object) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and is_instance_valid(Tread.here):
		var far := camera.global_position.distance_to(at)
		Tread.here.step(left, at, normal, on, global_rotation.y, Tread.Sole.SHOE, -3.0 - far, far < 9.0)


func _blend(modifier: SkeletonModifier3D, to: float) -> void:
	var tween := create_tween()
	tween.tween_property(modifier, "influence", to, 0.45).set_trans(Tween.TRANS_SINE)
