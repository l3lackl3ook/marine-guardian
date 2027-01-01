extends CharacterBody3D

## The research center's jet ski. Lives in the same scene as the town: Khem
## walks the pier, gets on (E), rides out with his buddy behind him, and slips
## into the water anywhere. Boarding swaps control from the on-foot player to
## this vehicle, with no scene cut.

@export var bounds_radius: float = 165.0
@export var bounds_center: Vector3 = Vector3(0, 0, 40)
@export var dock_pos: Vector3 = Vector3(3, 1.0, 26)
@export var rest_y: float = 0.0   # the sea-surface height the hull rides at
@export var home_pos: Vector3 = Vector3(3, 0, 34)   # docked spot to return to

signal interact_prompt(text: String)

var player_ref: Node3D = null
var hud_ref: Node = null

var camera: Camera3D
var _rider: ActorRig
var _driving: bool = false
var _motion := HullMotion.new()
var _hull := Afloat.new(HULL_LEN, HULL_BEAM, 1.0)
var _wake: Wake
var _spray: GPUParticles3D
var _engine: AudioStreamPlayer
var _gas := 0.0
var _quiet := 0.0
var _current_dive: Node = null
var _near_dock: bool = false
var _near_fuel: bool = false
@export_range(0.0, 100.0, 0.1) var fuel_percent: float = 100.0

const KHEM_MODEL := "res://assets/characters/khem_diver/khem_diver.glb"
const KHEM_ANIMS := "res://assets/characters/khem_hd/khem_hd_animations.tres"

# Measured from the GLB by tests/jetski_inspect.gd and tests/jetski_profile.gd:
# the hull runs along X with the bow at -X, 1.898 long, 0.918 wide.
const JETSKI_MODEL := "res://assets/props/vehicles/jetski_pbr.glb"
const HULL_LEN := 3.1
const MODEL_SCALE := HULL_LEN / 1.898
const MODEL_YAW_DEG := -90.0
const MODEL_Y := 0.41                # hull bottom 0.22 m under the waterline
const HULL_BEAM := 1.5

# Where the riders' hip joints go: saddle top plus the flesh between.
const PILOT_HIPS := Vector3(0.0, 0.80, 0.42)
const PILLION_HIPS := Vector3(0.0, 0.86, 0.95)
const BAR_GRIP := Vector3(0.40, 1.02, -0.02)
const PILOT_FOOT := Vector3(0.36, 0.30, 0.08)
const PILLION_FOOT := Vector3(0.38, 0.32, 0.62)
const PILLION_HOLD := Vector3(0.20, 1.02, 0.60)

var _rider_pose: RidePoseModifier
var _cam_rest: Transform3D
var _cam_pivot: Node3D
var _cam_yaw: float = 0.0
var _cam_pitch: float = 0.0

## How close to the buoy a dive counts as the survey.
const SURVEY_RANGE := 26.0

## Seconds on land before somebody brings an abandoned jet ski in.
const TOW_AFTER := 3.0
var _ashore := 0.0


func _ready() -> void:
	collision_layer = 1 | 2
	collision_mask = 1
	add_to_group("interactable")
	add_to_group("map_marker")
	set_meta("map_color", Color(1.0, 0.62, 0.2))

	# Chase camera (rides with the boat) — not current until boarded.
	var pivot := Node3D.new()
	pivot.name = "CamPivot"
	pivot.top_level = true
	add_child(pivot)
	_cam_pivot = pivot
	camera = Camera3D.new()
	camera.fov = 66.0
	camera.position = Vector3(0, 4.4, 10.5)
	camera.rotation_degrees = Vector3(-15, 0, 0)
	pivot.add_child(camera)
	_cam_rest = camera.transform   # chase pose — the glide target when boarding

	_build_deck_collision()
	_load_boat()
	_wake = Wake.new()
	add_child(_wake)
	_spray = _make_spray()
	_engine = AudioStreamPlayer.new()
	_engine.bus = "SFX"
	_engine.stream = _engine_loop()
	_engine.volume_db = -60.0
	add_child(_engine)


## A jet ski has no walkable cockpit — you sit astride it. One convex-safe BOX
## for the hull is all the collision it needs: it blocks the player from walking
## through the machine and gives the pier something solid to bump. Box shapes
## keep the web export safe (trimesh colliders crash it).
func _build_deck_collision() -> void:
	var hull := CollisionShape3D.new()
	var hb := BoxShape3D.new()
	hb.size = Vector3(HULL_BEAM * 0.82, 0.62, HULL_LEN * 0.94)
	hull.shape = hb
	hull.position.y = 0.10
	add_child(hull)


func _load_boat() -> void:
	var visual := (load(JETSKI_MODEL) as PackedScene).instantiate() as Node3D
	visual.name = "JetSkiVisual"
	add_child(visual)
	visual.rotation_degrees.y = MODEL_YAW_DEG
	visual.scale = Vector3.ONE * MODEL_SCALE
	visual.position.y = MODEL_Y
	var saddle := Node3D.new()
	saddle.name = "Pilot"
	add_child(saddle)
	_rider = ActorRig.spawn(saddle, KHEM_MODEL, KHEM_ANIMS, 1.8)
	DiveGear.wear(_rider.model, false)
	saddle.position = PILOT_HIPS - _rider.motion.seat_hips
	_rider.play(RigMotion.SIT)
	_rider_pose = RidePoseModifier.new()
	_rider_pose.lean_deg = 16.0
	_rider.add_modifier(_rider_pose)
	_rider.visible = false


func _make_spray() -> GPUParticles3D:
	var made := GPUParticles3D.new()
	made.amount = 90
	made.lifetime = 0.9
	made.amount_ratio = 0.0
	made.local_coords = false
	made.position = Vector3(0.0, -0.1, HULL_LEN * 0.5)
	var law := ParticleProcessMaterial.new()
	law.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	law.emission_box_extents = Vector3(0.32, 0.03, 0.1)
	law.direction = Vector3(0.0, 0.55, 1.0)
	law.spread = 26.0
	law.initial_velocity_min = 2.0
	law.initial_velocity_max = 4.6
	law.gravity = Vector3(0.0, -8.0, 0.0)
	law.scale_min = 0.5
	law.scale_max = 1.4
	var thin := GradientTexture1D.new()
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 1.0, 1.0, 0.75))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	thin.gradient = fade
	law.color_ramp = thin
	made.process_material = law
	var drop := QuadMesh.new()
	drop.size = Vector2(0.16, 0.16)
	drop.material = SoftDot.material(Color(0.94, 0.98, 1.0))
	made.draw_pass_1 = drop
	add_child(made)
	return made


static func _engine_loop() -> AudioStream:
	var sound := load(GameManager.SFX_BOAT).duplicate() as AudioStreamMP3
	sound.loop = true
	return sound


## Hands and feet are world-space goals, so they follow every bob and lean.
func _hold_on(pose: RidePoseModifier, hand: Vector3, foot: Vector3, fingers: Vector3) -> void:
	var mirror := Vector3(-1.0, 1.0, 1.0)
	pose.right_target = to_global(hand)
	pose.left_target = to_global(hand * mirror)
	pose.right_grip_dir = global_basis * fingers
	pose.left_grip_dir = global_basis * (fingers * mirror)
	var elbow := hand + Vector3(0.34, -0.30, 0.32)
	pose.right_pole = to_global(elbow)
	pose.left_pole = to_global(elbow * mirror)
	pose.right_foot = to_global(foot)
	pose.left_foot = to_global(foot * mirror)
	var knee := foot + Vector3(0.16, 0.6, -0.5)
	pose.right_knee = to_global(knee)
	pose.left_knee = to_global(knee * mirror)


func _update_riders() -> void:
	if not _rider.visible:
		return
	_hold_on(_rider_pose, BAR_GRIP, PILOT_FOOT, Vector3(-0.35, -0.35, -0.85))
	var buddy := _companion()
	if buddy and buddy.is_riding():
		_hold_on(buddy.ride_pose(), PILLION_HOLD, PILLION_FOOT, Vector3(-0.8, -0.1, -0.6))


func _companion() -> Node:
	return get_tree().get_first_node_in_group("companion_follower")


func get_prompt() -> String:
	return "Ride the jet ski"


var _boarding: bool = false


## Called by the on-foot player's interact when standing next to the boat.
func interact(_who: Node) -> void:
	if not _driving and not _boarding:
		board()


## Boarding is a real move now: Khem leaps in a visible arc from where he
## stands up onto the helm, THEN control hands over — no teleport.
func board() -> void:
	if _boarding:
		return
	_boarding = true
	remove_from_group("interactable")
	if is_instance_valid(player_ref):
		player_ref.set_physics_process(false)
		player_ref.face_toward(global_position)
		if player_ref.has_method("_set_anim"):
			player_ref._set_anim("ual1_Jump", 1.0)
		var start: Vector3 = player_ref.global_position
		var tw := create_tween()
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(player_ref):
				var p: Vector3 = start.lerp(to_global(_rider.get_parent().position), t)
				p.y += sin(t * PI) * 1.1
				player_ref.global_position = p
		, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(_finish_board)
	else:
		_finish_board()


func _finish_board() -> void:
	_boarding = false
	_driving = true
	_rider.visible = true
	if is_instance_valid(player_ref) and player_ref.has_method("gear_up"):
		player_ref.gear_up()
	var buddy := _companion()
	if buddy:
		buddy.mount_to(self, PILLION_HIPS)
	_update_riders()
	# Free-look camera starts behind the boat; capture the mouse so dragging it
	# swings the view to the sides.
	_cam_yaw = 0.0
	_cam_pitch = 0.0
	if _cam_pivot:
		_cam_pivot.global_position = global_position
		_cam_pivot.global_rotation = Vector3(0.0, _motion.yaw, 0.0)
	Pointer.hold()
	# Glide the camera from wherever the on-foot camera was into the boat's
	# chase pose — boarding reads as one continuous move, not a hard cut/warp.
	var prev_cam := get_viewport().get_camera_3d()
	if is_instance_valid(player_ref) and player_ref.has_method("set_active"):
		player_ref.set_active(false)
	GameManager.active_avatar = self
	if camera:
		camera.make_current()
		if prev_cam and prev_cam != camera:
			camera.global_transform = prev_cam.global_transform
			var tw := create_tween()
			tw.tween_property(camera, "transform", _cam_rest, 0.9)\
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hull.knock(0.35, 0.0, 0.25)
	if hud_ref and hud_ref.has_method("bind_vehicle"):
		hud_ref.bind_vehicle(self)
	Story.report("board")
	AudioManager.play_sfx_path(GameManager.SFX_BOAT, -6.0)


func disembark() -> void:
	_driving = false
	_moor()
	_rider.visible = false
	var buddy := _companion()
	if buddy:
		buddy.dismount()
		buddy.global_position = dock_pos + Vector3(0.0, 0.0, -1.6)
	add_to_group("interactable")
	if is_instance_valid(player_ref) and player_ref.has_method("set_active"):
		player_ref.global_position = dock_pos
		player_ref.set_active(true)
		if player_ref.has_method("exit_water"):
			player_ref.exit_water()   # stepping onto the pier = back on foot
	interact_prompt.emit("")
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -6.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _driving:
		return
	# Free-look: drag the mouse to swing the camera around the boat (look to the
	# sides / behind while you drive).
	if event is InputEventMouseMotion and Pointer.is_held():
		var turn: Vector2 = event.relative * 0.005 * Settings.mouse
		_cam_yaw = wrapf(_cam_yaw - turn.x, -PI, PI)
		_cam_pitch = clampf(_cam_pitch - turn.y * 0.8 * (-1.0 if Settings.invert_y else 1.0), -0.45, 0.6)
	if event.is_action_pressed("interact"):
		if _near_dock:
			disembark()
		elif _near_fuel:
			_refuel_at_marina()
		elif is_instance_valid(_current_dive) and _current_dive.has_method("interact"):
			_current_dive.interact(self)
		else:
			_anchor_dive()


## Anchor anywhere on open water and jump in — free diving with no scene load.
## The boat waits right here; swim back and press E to climb aboard again.
func _anchor_dive() -> void:
	_driving = false
	_hull.knock(0.5, 0.0, 0.5)
	_rider.visible = false
	add_to_group("interactable")
	if is_instance_valid(player_ref):
		# A REAL dive off the gunwale: Khem stands up at the helm, leaps in an
		# arc over the side and splashes into the sea beside the hull.
		var start: Vector3 = to_global(_rider.get_parent().position)
		var splash := global_position + Basis(Vector3.UP, _motion.yaw).x * 2.3
		splash.y = rest_y - 1.4
		if player_ref.has_method("set_active"):
			player_ref.set_active(true)
		player_ref.set_physics_process(false)
		player_ref.global_position = start
		if player_ref.has_method("_set_anim"):
			player_ref._set_anim("ual1_Jump", 1.1)
		var tw := create_tween()
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(player_ref):
				var p: Vector3 = start.lerp(splash, t)
				p.y += sin(t * PI) * 0.8
				player_ref.global_position = p
		, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if is_instance_valid(player_ref):
				AudioManager.play_sfx_path("res://assets/audio/sfx/player/player_dive_splash.mp3", -4.0)
				if player_ref.has_method("enter_water"):
					player_ref.enter_water()
				player_ref.set_physics_process(true)
			var buddy := _companion()
			if buddy:
				buddy.dismount()
				buddy.global_position = global_position - global_basis.x * 1.9 + Vector3.DOWN * 1.3
		)
	interact_prompt.emit("")
	_report_dive()


## Diving is fine anywhere, but the count needs the reef below the buoy.
func _report_dive() -> void:
	if not Story.needs("dive"):
		return
	var buoy: Vector3 = get_parent().story_places()["buoy"]
	if Vector2(global_position.x - buoy.x, global_position.z - buoy.z).length() < SURVEY_RANGE:
		Story.report("dive")
	elif hud_ref:
		hud_ref.show_toast("The survey reef is below the orange buoy, further out.", Color(1.0, 0.88, 0.55))


func _process(delta: float) -> void:
	if not _driving:
		_tow_home(delta)
	_update_riders()


## Khem left it out at sea and came ashore another way. Without this he would
## stand on an empty pier with no way back out.
func _tow_home(delta: float) -> void:
	var out_at_sea := Vector2(global_position.x - home_pos.x, global_position.z - home_pos.z).length() > 12.0
	var on_land: bool = not _boarding and is_instance_valid(player_ref) and player_ref.mode == 0 and player_ref.is_on_floor()
	_ashore = _ashore + delta if out_at_sea and on_land else 0.0
	if _ashore > TOW_AFTER:
		_ashore = 0.0
		_moor()
		hud_ref.show_toast("Chai towed your jet ski back to the pier.")


func _moor() -> void:
	_motion = HullMotion.new()
	_motion.yaw = PI
	velocity = Vector3.ZERO
	global_position = Vector3(home_pos.x, rest_y, home_pos.z)
	_hull.settle(global_position, PI)
	_sit_on_the_water()


## Points the hull without a splash, for the scene that puts it at its berth.
func lie(yaw: float) -> void:
	_motion.yaw = yaw
	_hull.settle(global_position, yaw)
	_sit_on_the_water()


func _sit_on_the_water() -> void:
	_wake.level = rest_y + 0.12
	global_basis = _hull.pose(_motion.yaw)
	global_position.y = rest_y + _hull.heave


func _physics_process(delta: float) -> void:
	var gas := Input.get_axis("move_back", "move_forward") if _driving else 0.0
	var rudder := Input.get_axis("move_right", "move_left") if _driving else 0.0
	_gas = move_toward(_gas, gas, 1.8 * delta)
	_motion.step(_gas, rudder, delta)
	_stay_in_the_bay(delta)
	_drift_and_bump(delta)
	_hull.ride(global_position, _motion.yaw, delta, _motion.trim(_gas))
	_sit_on_the_water()
	_rider_pose.sway = lerpf(_rider_pose.sway, _hull.roll * 0.55, 1.0 - exp(-5.0 * delta))
	_churn()
	_hum(delta)
	if _driving:
		_follow_with_camera(delta)
		_scan_targets()


## Moves over the water and comes off whatever stands in it.
func _drift_and_bump(delta: float) -> void:
	velocity = _motion.velocity
	var way := velocity * delta
	for _again in 3:
		var hit := move_and_collide(way)
		if hit == null:
			break
		var hard := _motion.bump(hit.get_normal(), hit.get_position() - global_position)
		if hard > 0.8 and _quiet <= 0.0:
			_quiet = 0.35
			_hull.knock(hard * 0.05, hard * 0.06, signf(hit.get_normal().dot(global_basis.x)) * hard * 0.10)
			AudioManager.play_sfx_path(Footing.sound("hull_bump", 2), clampf(-16.0 + hard * 2.0, -16.0, -3.0), 0.08)
			_ripple(hit.get_position(), clampf(hard * 0.12, 0.1, 0.5))
			if hit.get_collider().has_method("nudged"):
				hit.get_collider().nudged(-hit.get_normal(), hard)
		way = hit.get_remainder().slide(hit.get_normal()) * 0.6
		way.y = 0.0
	velocity = _motion.velocity
	_quiet = maxf(_quiet - delta, 0.0)


## Beyond the islets the swell turns everybody back.
func _stay_in_the_bay(delta: float) -> void:
	var out := Vector3(global_position.x - bounds_center.x, 0.0, global_position.z - bounds_center.z)
	var past := out.length() - bounds_radius
	if past > 0.0:
		_motion.velocity -= out.normalized() * minf(past, 20.0) * 0.9 * delta


func _churn() -> void:
	var run := _motion.along()
	var force := clampf(absf(run) / 9.0, 0.0, 1.0)
	var stern := global_position - WalkMotion.heading(_motion.yaw) * HULL_LEN * 0.46
	_wake.trail(stern, _motion.yaw, HULL_BEAM * 0.42, force)
	_spray.amount_ratio = smoothstep(2.0, 9.0, run) * (0.35 + 0.65 * maxf(_gas, 0.0))
	_spray.emitting = _spray.amount_ratio > 0.02


func _ripple(at: Vector3, strength: float) -> void:
	get_tree().call_group("sea_surface", "ripple", at, strength)


func _hum(delta: float) -> void:
	var loud := (-15.0 + 8.0 * absf(_gas)) if _driving else -60.0
	_engine.volume_db = move_toward(_engine.volume_db, loud, (90.0 if _driving else 45.0) * delta)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.72 + 0.35 * absf(_gas) + 0.03 * absf(_motion.along()), 1.0 - exp(-4.0 * delta))
	if _driving and not _engine.playing:
		_engine.play()
	elif not _driving and _engine.volume_db <= -59.0:
		_engine.stop()


## The view hangs behind the hull but does not roll with it.
func _follow_with_camera(delta: float) -> void:
	var ease_in := 1.0 - exp(-9.0 * delta)
	var at := global_position
	at.y = rest_y + _hull.heave * 0.35
	_cam_pivot.global_position = _cam_pivot.global_position.lerp(at, 1.0 - exp(-14.0 * delta))
	_cam_pivot.rotation.y = lerp_angle(_cam_pivot.rotation.y, _motion.yaw + _cam_yaw, ease_in * 0.55)
	_cam_pivot.rotation.x = lerpf(_cam_pivot.rotation.x, _cam_pitch, ease_in)
	var rush := 0.0 if Settings.reduced_motion else smoothstep(5.0, 13.0, _motion.along())
	camera.fov = lerpf(camera.fov, 66.0 + 7.0 * rush, ease_in * 0.3)


func _scan_targets() -> void:
	# Near the dock? Offer to disembark.
	_near_dock = global_position.distance_to(dock_pos) < 7.5
	_near_fuel = false
	for fuel_point in get_tree().get_nodes_in_group("marine_fuel"):
		var fuel_node := fuel_point as Node3D
		if fuel_node and global_position.distance_to(fuel_node.global_position) < 5.0:
			_near_fuel = true
			break

	var nearest: Node = null
	var best_d := 8.0
	for obj in get_tree().get_nodes_in_group("dive_spot"):
		var n := obj as Node3D
		if n == null:
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			nearest = n
	_current_dive = nearest

	if _near_dock:
		interact_prompt.emit("Moor the jet ski at the pier")
	elif _near_fuel:
		interact_prompt.emit("Refuel the jet ski (%.0f%%)" % fuel_percent)
	elif nearest:
		interact_prompt.emit("Dive here")
	else:
		interact_prompt.emit("Dive here")


func _refuel_at_marina() -> void:
	_motion.velocity = Vector3.ZERO
	fuel_percent = 100.0
	interact_prompt.emit("Jet ski refuelled")
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -5.0)
