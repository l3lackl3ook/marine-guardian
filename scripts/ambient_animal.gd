extends Node3D

## Ambient animals render the authored GLB geometry. When an exported rigged
## copy is available beside it, that same geometry is used with a conservative
## limb-only skin so the fused low-poly body and tail keep their silhouette.

@export var model_path: String = ""
@export_enum("cat", "dog", "bird") var species: String = "cat"
@export var height_m: float = 0.4
@export var is_bird: bool = false
@export var wander_radius: float = 6.0
@export var speed: float = 1.4
@export var fly_height: float = 6.0
@export var model_yaw_fix_deg: float = 0.0
## Applied only when the separately exported, skinned GLB is in use. This keeps
## the authored source preview and a rigged runtime copy independently aligned.
@export var rigged_yaw_offset_deg: float = 0.0
@export var allow_pet_interaction := true

@export var gait_bob: float = 0.018
@export var gait_freq: float = 11.0
@export var gait_pitch: float = 0.018
@export var gait_roll: float = 0.012
## Locomotion is deliberately slower than the old direct-follow behavior. The
## animal turns, then eases into its stride; its clip rate follows metres/sec.
@export var acceleration: float = 1.7
@export var deceleration: float = 2.6
@export var turn_response: float = 5.4
@export var arrival_distance: float = 0.10
@export var slow_down_distance: float = 0.85
@export var limit_wander_to_area := false
@export var wander_min_x := -64.0
@export var wander_max_x := 64.0
@export var wander_min_z := -69.0
@export var wander_max_z := 3.3
## Short bursts break up the measured walk with the curious, playful movement
## of a pet. Translation remains acceleration-limited, so this is a real
## faster stride rather than a target-to-target teleport.
@export var playful_bursts := true
@export var burst_min_interval := 2.4
@export var burst_max_interval := 5.4
@export var burst_min_duration := 0.55
@export var burst_max_duration := 1.25

var _model: Node3D
var _animation_player: AnimationPlayer
var _has_authored_rig := false
var _using_rigged_model := false
var _home: Vector3
var _target: Vector3
var _retarget_t := 0.0
var _pause_len := 1.0
var _moving := false
var _spd := 0.0
var _t := 0.0
var _ang := 0.0
var _rng := RandomNumberGenerator.new()
var _affection_kind := ""
var _affection_t := 0.0
var _affection_duration := 0.0
var _treat_prop: MeshInstance3D
var _animation_rate := 0.0
var _playful_burst_t := 0.0
var _burst_cooldown := 0.0


func _ready() -> void:
	_rng.randomize()
	_home = position
	_target = position
	_ang = _rng.randf() * TAU
	_burst_cooldown = _rng.randf_range(0.9, 2.4)
	if is_bird:
		species = "bird"
	_load_source_model()
	if species == "bird":
		position.y = _home.y + fly_height
	elif allow_pet_interaction:
		add_to_group("interactable")


func _load_source_model() -> void:
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		push_warning("Ambient animal model is missing: %s" % model_path)
		return
	# A rigged copy is preferred only after it has been exported from the same
	# original geometry. Until then, the exact source GLB remains on screen.
	var selected_path := model_path
	var rigged_path := model_path.get_base_dir() + "/rigged/" + model_path.get_file().get_basename() + "_rigged.glb"
	if ResourceLoader.exists(rigged_path):
		selected_path = rigged_path
		_using_rigged_model = true
	var source_glb: Node3D
	# Godot can retain an older imported PackedScene while a rigged GLB is being
	# iterated in Blender. Runtime animals load the separate rigged copy through
	# GLTFDocument, so a changed skeleton/clip is never silently replaced by a
	# stale .import cache. Authored source previews still use ResourceLoader.
	var load_rigged_directly := _using_rigged_model and not Engine.is_editor_hint() and not OS.has_feature("web")
	if ResourceLoader.exists(selected_path) and not load_rigged_directly:
		var packed := load(selected_path) as PackedScene
		source_glb = packed.instantiate() as Node3D if packed else null
	else:
		# Newly exported GLBs can be loaded immediately, even before an open
		# editor writes their .import sidecar. This preserves a smooth rigging loop.
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var err := document.append_from_file(ProjectSettings.globalize_path(selected_path), state)
		source_glb = document.generate_scene(state) as Node3D if err == OK else null
	if source_glb == null:
		push_warning("Could not load ambient animal model: %s" % selected_path)
		return
	# Steering happens on this node. The fix node preserves the exact authored
	# orientation of the original GLB rather than changing or rebuilding it.
	_model = Node3D.new()
	_model.name = "SourceModelMotion"
	add_child(_model)
	var orientation_fix := Node3D.new()
	orientation_fix.name = "AuthoredOrientation"
	var runtime_yaw_fix := model_yaw_fix_deg
	if _using_rigged_model:
		runtime_yaw_fix += rigged_yaw_offset_deg
	orientation_fix.rotation.y = deg_to_rad(runtime_yaw_fix)
	_model.add_child(orientation_fix)
	orientation_fix.add_child(source_glb)
	ModelUtils.scale_to_height(source_glb, height_m)
	if species != "bird":
		ModelUtils.ground_model(source_glb, 0.0)
	var meshes := source_glb.find_children("*", "MeshInstance3D", true)
	if not meshes.is_empty():
		var first_mesh := meshes[0] as MeshInstance3D
		if first_mesh and not ModelUtils.has_vertex_normals(first_mesh):
			ModelUtils.generate_normals_for_all(source_glb)
	_has_authored_rig = not source_glb.find_children("*", "Skeleton3D", true, false).is_empty()
	var players := source_glb.find_children("*", "AnimationPlayer", true, false)
	if _has_authored_rig and not players.is_empty():
		_animation_player = players[0] as AnimationPlayer
		_play_authored_cycle()


func _play_authored_cycle() -> void:
	if _animation_player == null:
		return
	var desired := "fly" if species == "bird" else "walk"
	for clip in _animation_player.get_animation_list():
		if desired in String(clip).to_lower():
			var animation := _animation_player.get_animation(clip)
			if animation:
				animation.loop_mode = Animation.LOOP_LINEAR
			_animation_player.play(clip)
			_animation_player.speed_scale = 0.0
			return


func _process(delta: float) -> void:
	if _model == null:
		return
	_t += delta
	if _affection_t > 0.0:
		_play_affection(delta)
		return
	if species == "bird":
		_fly(delta)
	else:
		_walk(delta)


func _walk(delta: float) -> void:
	# GTA-style locomotion principle: do not translate along a new direction in
	# the same frame. Turn first, ramp speed, then travel on the facing vector.
	# This removes sideways skating and target-to-target visual warps.
	if not _moving:
		_update_playful_burst(delta, false)
		_retarget_t -= delta
		_spd = move_toward(_spd, 0.0, deceleration * delta)
		_apply_idle_pose(delta)
		if _retarget_t <= 0.0:
			_target = _pick_wander_target()
			_moving = position.distance_to(_target) > arrival_distance
		return

	var to_target := _target - position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance <= arrival_distance:
		_begin_idle()
		_apply_idle_pose(delta)
		return

	var desired_direction := to_target / distance
	var desired_yaw := atan2(-desired_direction.x, -desired_direction.z)
	var turn_weight := 1.0 - exp(-turn_response * delta)
	rotation.y = lerp_angle(rotation.y, desired_yaw, turn_weight)
	var angle_off := absf(wrapf(desired_yaw - rotation.y, -PI, PI))
	var arrival_scale := smoothstep(0.0, slow_down_distance, distance)
	var desired_speed := speed * _update_playful_burst(delta, true) * arrival_scale
	# A real animal slows its feet while taking a sharp corner rather than
	# gliding sideways toward the target.
	if angle_off > 0.82:
		desired_speed = 0.0
	var rate := acceleration if desired_speed > _spd else deceleration
	_spd = move_toward(_spd, desired_speed, rate * delta)

	var facing := -global_transform.basis.z
	facing.y = 0.0
	if facing.length_squared() > 0.0001 and _spd > 0.001:
		facing = facing.normalized()
		var travel := minf(_spd * delta, distance)
		position += facing * travel
	_apply_unskinned_gait(delta, _spd / maxf(speed, 0.01))


func _update_playful_burst(delta: float, has_stride: bool) -> float:
	if not playful_bursts or species == "bird":
		return 1.0
	if _playful_burst_t > 0.0:
		_playful_burst_t = maxf(0.0, _playful_burst_t - delta)
		return 1.7 if species == "cat" else 1.48
	_burst_cooldown = maxf(0.0, _burst_cooldown - delta)
	# Do not launch the burst while planted or in the first turn-only frames.
	if has_stride and _spd >= speed * 0.28 and _burst_cooldown <= 0.0:
		_playful_burst_t = _rng.randf_range(burst_min_duration, burst_max_duration)
		_burst_cooldown = _rng.randf_range(burst_min_interval, burst_max_interval)
		return 1.7 if species == "cat" else 1.48
	return 1.0


func _begin_idle() -> void:
	_moving = false
	_target = position
	_pause_len = _rng.randf_range(0.7, 1.8) if species == "cat" else _rng.randf_range(0.55, 1.55)
	_retarget_t = _pause_len


func _pick_wander_target() -> Vector3:
	# Keep the beach dog and all town animals on dry ground. A target that is
	# unreachable or in the sea is a common source of apparent teleporting.
	for _attempt in 8:
		var point := _home + Vector3(
			_rng.randf_range(-wander_radius, wander_radius), 0.0,
			_rng.randf_range(-wander_radius, wander_radius))
		if (not limit_wander_to_area or _inside_wander_area(point)) and GroundNav.clear_between(global_position, point):
			return point
	return position


func _inside_wander_area(point: Vector3) -> bool:
	return point.x >= wander_min_x and point.x <= wander_max_x \
		and point.z >= wander_min_z and point.z <= wander_max_z


## A source GLB that has not yet received its separate rigged copy keeps a
## restrained body motion; rigged variants play their authored walk clips.
func _apply_unskinned_gait(delta: float, pace: float) -> void:
	if _has_authored_rig:
		# One cycle represents one measured step. Matching it to world speed is
		# what prevents the feet from looking as if they slide or teleport.
		var stride_m := 0.15 if species == "cat" else 0.28
		# The high end is reached only during a short playful burst. The clip
		# still follows physical metres/stride, which protects planted feet.
		var desired_rate := clampf(_spd / stride_m, 0.38, 3.7 if species == "cat" else 3.15)
		_animation_rate = move_toward(_animation_rate, desired_rate, 4.5 * delta)
		var step := _t * TAU * _animation_rate
		_model.position.y = sin(step * 2.0) * gait_bob * 0.42 * pace
		_model.rotation.x = sin(step) * gait_pitch * 0.5 * pace
		_model.rotation.z = sin(step * 0.5) * gait_roll * 0.5 * pace
		_model.rotation.y = lerpf(_model.rotation.y, 0.0, 6.0 * delta)
		if _animation_player:
			_animation_player.speed_scale = _animation_rate
		return
	var stride := _t * gait_freq
	var pulse := sin(stride)
	var phase_offset := 0.65 if species == "cat" else 0.0
	_model.position.y = absf(sin(stride + phase_offset)) * gait_bob * pace
	_model.rotation.x = sin(stride * 0.5) * gait_pitch * pace
	_model.rotation.z = sin(stride) * gait_roll * pace
	_model.rotation.y = lerpf(_model.rotation.y, 0.0, 7.0 * delta)


func _apply_idle_pose(delta: float) -> void:
	if _has_authored_rig:
		_animation_rate = move_toward(_animation_rate, 0.0, 5.5 * delta)
		# Reset to a planted contact pose once the animal has stopped, instead of
		# freezing a raised paw midway through an animation loop.
		_model.position.y = lerpf(_model.position.y, 0.0, 6.0 * delta)
		var calm_breath := sin(_t * (1.35 if species == "cat" else 1.75))
		var sniff := clampf(sin((_pause_len - _retarget_t) * PI * 0.72), 0.0, 1.0)
		_model.rotation.x = lerpf(_model.rotation.x, -0.035 * sniff + calm_breath * 0.008, 5.0 * delta)
		_model.rotation.z = lerpf(_model.rotation.z, calm_breath * 0.008, 5.0 * delta)
		_model.rotation.y = lerpf(_model.rotation.y, 0.0, 6.0 * delta)
		if _animation_player:
			_animation_player.speed_scale = 0.0
			_animation_player.seek(0.0, true)
		return
	var progress := clampf(1.0 - _retarget_t / maxf(_pause_len, 0.01), 0.0, 1.0)
	var sniff := clampf(sin(progress * PI * 1.45), 0.0, 1.0)
	_model.position.y = lerpf(_model.position.y, 0.0, 5.0 * delta)
	_model.rotation.x = lerpf(_model.rotation.x, 0.08 * sniff, 4.0 * delta)
	_model.rotation.y = lerpf(_model.rotation.y, sin(_t * 1.2) * 0.12 * clampf(progress * 2.0 - 0.7, 0.0, 1.0), 3.0 * delta)
	_model.rotation.z = lerpf(_model.rotation.z, 0.0, 5.0 * delta)


func get_prompt() -> String:
	if species == "bird" or not allow_pet_interaction:
		return ""
	var pet_name := "cat" if species == "cat" else "dog"
	return "[E] Pet %s   [Shift+E] Feed (%d treats)" % [pet_name, GameManager.consumable_count("pet_treat")]


func interact(player: Node, force_feed := false) -> void:
	if species == "bird" or _affection_t > 0.0:
		return
	var wants_feed := force_feed or Input.is_key_pressed(KEY_SHIFT)
	if wants_feed:
		if GameManager.consumable_count("pet_treat") <= 0:
			_show_pet_toast("No Island Pet Treats left")
			return
		if not _start_affection("feed", player):
			return
		GameManager.take_consumable("pet_treat")
		_show_pet_toast("%s happily eats the treat!" % ("The cat" if species == "cat" else "The dog"))
	else:
		if not _start_affection("pet", player):
			return
		_show_pet_toast("%s leans into your hand." % ("The cat" if species == "cat" else "The dog"))


func _start_affection(kind: String, player: Node) -> bool:
	# Face the player before asking for Khem's head target. This makes the muzzle
	# location correct from the first IK frame instead of correcting a frame late.
	if player is Node3D:
		var toward_player := (player as Node3D).global_position - global_position
		toward_player.y = 0.0
		if toward_player.length_squared() > 0.0025:
			rotation.y = atan2(-toward_player.x, -toward_player.z)
	# The player must be close enough for their real hand IK to reach the head.
	# This happens before changing the animal's state, so a pet cannot be
	# triggered from the generic 4.2m interaction scan at a distance.
	if player and player.has_method("start_pet_interaction"):
		if not bool(player.start_pet_interaction(self, kind, 2.15 if kind == "feed" else 2.30)):
			return false
	_affection_kind = kind
	_affection_duration = 2.15 if kind == "feed" else 2.30
	_affection_t = _affection_duration
	_moving = false
	_spd = 0.0
	_target = position
	if _animation_player:
		_animation_player.seek(0.0, true)
		_animation_player.speed_scale = 0.0
	if kind == "feed":
		_spawn_treat()
	_play_affection_response(kind)
	return true


## World-space target for Khem's hand. AmbientAnimal's root always faces the
## player during affection, so local -Z is the animal's muzzle/head direction.
func get_pet_head_position() -> Vector3:
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	else:
		forward = forward.normalized()
	var head_forward := 0.19 if species == "cat" else 0.30
	var head_height := height_m * (0.68 if species == "cat" else 0.76)
	return global_position + forward * head_forward + Vector3.UP * head_height


func _play_affection(delta: float) -> void:
	_affection_t = maxf(0.0, _affection_t - delta)
	var progress := 1.0 - _affection_t / maxf(_affection_duration, 0.01)
	var bow := sin(progress * PI)
	if _affection_kind == "feed":
		# A soft head-down bow toward the biscuit, followed by a happy lift.
		_model.rotation.x = -0.18 * bow
		_model.rotation.y = sin(progress * TAU) * 0.055 * bow
		_model.position.y = 0.018 * sin(progress * PI * 2.0)
		_model.position.z = -0.030 * bow
	else:
		# A gentle nuzzle/head-rub without tugging unsafe neck/tail vertices in
		# the imported mesh.
		_model.rotation.x = -0.10 * bow
		_model.rotation.y = sin(progress * TAU * 1.45) * (0.12 if species == "cat" else 0.075) * bow
		_model.rotation.z = sin(progress * TAU * 1.5) * (0.045 if species == "dog" else 0.028) * bow
		_model.position.y = (0.024 if species == "dog" else 0.015) * sin(progress * PI * 2.0)
		_model.position.z = -0.035 * bow
	if _affection_t <= 0.0:
		_affection_kind = ""
		_model.position = Vector3.ZERO
		_model.rotation = Vector3.ZERO
		if _treat_prop:
			_treat_prop.queue_free()
			_treat_prop = null


func _spawn_treat() -> void:
	if _treat_prop or _model == null:
		return
	_treat_prop = MeshInstance3D.new()
	_treat_prop.name = "PetTreat"
	var biscuit := SphereMesh.new()
	biscuit.radius = 0.035
	biscuit.height = 0.07
	_treat_prop.mesh = biscuit
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.93, 0.62, 0.20)
	material.roughness = 0.85
	_treat_prop.material_override = material
	_model.add_child(_treat_prop)
	_treat_prop.position = Vector3(0.0, 0.035, -0.24)


func _play_affection_response(kind: String) -> void:
	var sfx := GameManager.SFX_CAT_AFFECTION if species == "cat" else GameManager.SFX_DOG_AFFECTION
	AudioManager.play_sfx_path(sfx, -15.0 if species == "cat" else -18.0, 0.08)
	_spawn_affection_hearts(Color(1.0, 0.42, 0.63) if kind == "pet" else Color(1.0, 0.72, 0.24))


## A clear, world-space acknowledgement that survives any imported animal rig:
## the pet looks responsive even when its source GLB only ships a walk cycle.
func _spawn_affection_hearts(color: Color) -> void:
	if _model == null:
		return
	for index in 3:
		var heart := Label3D.new()
		heart.name = "PetLoveHeart"
		heart.text = "♥"
		heart.font_size = 64
		heart.outline_size = 12
		heart.pixel_size = 0.0018
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		heart.modulate = color
		heart.outline_modulate = Color(0.20, 0.06, 0.10, 0.92)
		add_child(heart)
		var side := (index - 1) * 0.09
		heart.position = Vector3(side, height_m * 1.05, height_m * 0.55 + index * 0.05)
		var end_position := heart.position + Vector3(side * 0.6, 0.22 + index * 0.06, 0.08)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(heart, "position", end_position, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(heart, "modulate:a", 0.0, 0.48).set_delay(0.36)
		tween.tween_property(heart, "scale", Vector3(1.18, 1.18, 1.18), 0.32)
		tween.chain().tween_callback(heart.queue_free)


func _show_pet_toast(message: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast(message, Color(1.0, 0.78, 0.45))


func _fly(delta: float) -> void:
	# The original gull remains intact. Its flight path and bank are intentionally
	# subtle because the source model has no separate wing meshes to animate.
	_ang += speed * 0.31 * delta
	var radius_x := wander_radius
	var radius_z := wander_radius * 0.72
	position.x = _home.x + cos(_ang) * radius_x
	position.z = _home.z + sin(_ang) * radius_z
	position.y = _home.y + fly_height + sin(_t * 0.73) * 1.1
	var tangent := Vector3(-sin(_ang) * radius_x, 0.0, cos(_ang) * radius_z).normalized()
	rotation.y = atan2(-tangent.x, -tangent.z)
	var bank := clampf(speed * 0.04, 0.05, 0.13) * signf(sin(_ang))
	if _has_authored_rig:
		_model.position = Vector3.ZERO
		_model.rotation.z = bank
		_model.rotation.x = -cos(_t * 0.73) * 0.05
		if _animation_player:
			_animation_player.speed_scale = 1.0
		return
	_model.rotation.z = lerp(_model.rotation.z, bank, 2.5 * delta)
	_model.rotation.x = -cos(_t * 0.73) * 0.08
	_model.position.y = sin(_t * 3.6) * 0.012
