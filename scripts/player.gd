extends CharacterBody3D

## Khem on foot and in the water. `WalkMotion` and `DiveMotion` carry his
## weight, `FootPlacer` and `DiverPose` turn that into feet and fins, and this
## script decides which of them is in charge.

enum Mode { WALK, SWIM }

@export var mode: int = Mode.WALK

@export var walk_speed: float = 2.4
@export var run_speed: float = 5.2
@export var jump_velocity: float = 6.0
@export var gravity: float = 22.0

## Resting height of the sea.
@export var water_level: float = 0.0
## A scene with a shore: he can wade in, swim out and stand up again, and the
## air above the water is free.
@export var amphibious: bool = false

var _wetsuit: bool = false   # V toggles dive gear on land

var _amphib_cd: float = 0.0   # cooldown between water/land swaps (anti-flicker)
var _sprint_ok: bool = true   # sprint hysteresis latch (see _wants_to_run)
var _running_now: bool = false
var _tank_warn_cd: float = 0.0

var _walk := WalkMotion.new()
var _dive := DiveMotion.new()
var _feet: FootPlacer
var _diver: DiverPose
var _bubbles: BreathBubbles
var _shape: CollisionShape3D
var _outfit := ""
var _yaw := 0.0
var _yaw_before := 0.0
var _turning := 0.0
var _pitch := 0.0
## 0 upright, 1 stretched out in the water.
var _lie := 0.0
## At the surface, with air to breathe.
var _awash := false
## What the eye still has to catch up after he was set down somewhere else.
var _slip := Vector3.ZERO
## The view follows the average of his kicks instead of every single one.
var _drift := Vector3.ZERO
var _lag := Vector3.ZERO
var _swept := false
var _breathed_out := false
var _silt_rest := 0.0
## Out of air: nothing but up until he breathes again.
var _gasping := false
var _beep := 0.0

@export var dash_speed: float = 11.0
@export var dash_duration: float = 0.55
@export var dash_cooldown: float = 1.3

@export var mouse_sensitivity: float = 0.0024
@export var camera_distance: float = 5.5
@export var camera_height: float = 1.6
## A swimmer lies this high above the point he is moved by.
const SWIM_EYE := 1.12

## Water depth at which he starts to swim, and at which he can stand again.
const SWIM_AT := 0.95
const STAND_AT := 0.80
## How far below his floating line still counts as the surface.
const AWASH := 0.45
const UPRIGHT := Transform3D(Basis(), Vector3(0.0, 0.9, 0.0))
const TALL := 1.8
const WIDE := 0.35
## Fins this close to the bottom stir it up.
const STIRS_WITHIN := 0.95

signal oxygen_changed(current: float, maximum: float)
signal forced_surface()
signal photo_result(species_id: String, is_new: bool, sp_name: String)
signal interact_prompt(text: String)

var camera_pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var mesh_root: Node3D
var anim_player: AnimationPlayer
var _current_anim: String = ""
var _motion: RigMotion

var camera_rotation: Vector2 = Vector2.ZERO
var oxygen: float = 130.0
var _surfaced_triggered: bool = false
var _current_interactable: Object = null
var _photo_cooldown: float = 0.0

# Phone rig: a real 3D device with a DIEGETIC screen (SubViewport lens) plus
# runtime arm IK. Two apps: "camera" (photos, front/back lens) and "map".
var _phone: Node3D = null
var _hands: PhoneHands
## 0 in the pocket, 1 in front of his eyes.
var _raised := 0.0
var _held := Vector3.ZERO
var _pose_mod: PhotoPoseModifier = null
var _pet_pose_mod: PetPoseModifier = null
var _sit_mod: SitModifier = null
var _guitar_hold: GuitarHold = null
var _phone_mode: String = ""   # "", "camera", "map"
var _selfie: bool = false
var _zoom01: float = 0.27
var _tap_t: float = 0.0

var _active: bool = true
var _aiming: bool = false
var _dashing: bool = false
var _dash_t: float = 0.0
var _dash_cd: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD

# Eating/drinking + performing (guitar / karaoke) freeze movement and lock the
# locomotion state machine onto a chosen clip.
var _consume_t: float = 0.0
var _performing: bool = false
## Set by the HUD while a conversation is open: Khem stands still and listens.
var talking := false
var _perform_anim: String = ""

# Close-range animal interaction. The seated leg clip is lowered to a grounded
# half-kneel while PetPoseModifier layers a reach limited by Khem's real arm.
var _pet_t: float = 0.0
var _pet_duration: float = 0.0
var _pet_kind: String = ""
var _pet_target: Node3D = null
const PET_REACH_DISTANCE: float = 1.35
const PET_MAX_AUTO_APPROACH: float = 0.72
const PET_OPEN_SIDE := deg_to_rad(38.0)

const STAMINA_RUN_DRAIN: float = 10.0   # per second while sprinting
const STAMINA_DASH_COST: float = 18.0
# Fast recovery: a few seconds' breather and you can sprint again — running
# should feel encouraged, not punished.
const STAMINA_REGEN: float = 26.0

# Khem swaps outfits by activity: street clothes on land, the diving suit in
# the sea. Both stand on the same skeleton, so they share their clips.
const KHEM_LAND_MODEL := "res://assets/characters/khem_hd/khem_hd.glb"
const KHEM_LAND_ANIMS := "res://assets/characters/khem_hd/khem_hd_animations.tres"
const KHEM_DIVE_MODEL := "res://assets/characters/khem_diver/khem_diver.glb"

var oxygen_max: float = 130.0


func _player_model_paths() -> Array:
	if _wetsuit:
		return [KHEM_DIVE_MODEL, KHEM_LAND_ANIMS]
	return [KHEM_LAND_MODEL, KHEM_LAND_ANIMS]


## V on land: suit up (scuba + oxygen tank equipped) or change back.
## Routed through the inventory equip state so BOTH paths (V key and the
## Inventory UI's Equip button) run the same suit-up sequence.
func toggle_wetsuit() -> void:
	if mode != Mode.WALK or _consume_t > 0.0 or _pet_t > 0.0:
		return
	GameManager.set_equipped("oxygen_tank", not GameManager.is_equipped("oxygen_tank"))


## Fired by GameManager.inventory_changed: equipping the tank on land plays a
## real gear-up moment — Khem stops, works the straps (anim), THEN the wetsuit
## appears. No instant costume pops.
func _on_inventory_changed() -> void:
	if mode != Mode.WALK:
		return
	var want := GameManager.is_equipped("oxygen_tank")
	if want == _wetsuit or _consume_t > 0.0:
		return
	_consume_t = 1.3   # roots Khem + plays the gear-handling clip
	_set_anim("ual1_Drink", 1.0)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast("Suiting up..." if want else "Changing back...", Color(0.6, 0.9, 1.0))
	await get_tree().create_timer(0.8).timeout
	if mode != Mode.WALK:
		return
	_wetsuit = want
	_swap_model()
	if hud and hud.has_method("show_toast"):
		if _wetsuit:
			hud.show_toast("Wetsuit + oxygen tank on — ready to dive!", Color(0.5, 0.9, 1.0))
		else:
			hud.show_toast("Back to street clothes.", Color(0.9, 0.9, 0.8))


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4 | GroundNav.PEOPLE_LAYER   # world, pier guard rails, people

	camera_pivot = Node3D.new()
	camera_pivot.name = "CameraPivot"
	add_child(camera_pivot)
	camera_pivot.position.y = camera_height

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = camera_distance
	spring_arm.collision_mask = 1
	camera_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 62.0
	spring_arm.add_child(camera)
	camera.make_current()
	GameManager.active_avatar = self

	var body := CapsuleShape3D.new()
	body.height = TALL
	body.radius = WIDE
	_shape = CollisionShape3D.new()
	_shape.shape = body
	_shape.transform = UPRIGHT
	add_child(_shape)

	mesh_root = Node3D.new()
	mesh_root.name = "MeshRoot"
	add_child(mesh_root)

	_phone = PhoneProp.build()
	_phone.visible = false
	add_child(_phone)
	_hands = PhoneHands.new()
	_hands.visible = false
	add_child(_hands)
	_phone.app_selected.connect(_on_phone_app)
	_phone.call_answered.connect(_on_call_answered)

	_wetsuit = mode == Mode.SWIM
	_load_character()

	GameManager.inventory_changed.connect(_on_inventory_changed)

	# Sun the skipper extends dive time when she's the active companion.
	oxygen_max = GameManager.oxygen_capacity + GameManager.companion_oxygen_bonus()
	oxygen = oxygen_max
	if mode == Mode.SWIM:
		_surfaced_triggered = false
		oxygen_changed.emit(oxygen, oxygen_max)
		camera_rotation.y = -0.2


func _load_character() -> void:
	var paths := _player_model_paths()
	var model_path: String = paths[0]
	var anims_path: String = paths[1]
	_outfit = model_path
	var scene := load(model_path) as PackedScene
	if scene == null:
		return
	var model := scene.instantiate()
	mesh_root.add_child(model)
	ModelUtils.setup_character_for_movement(model, 1.8)
	var meshes := model.find_children("*", "MeshInstance3D", true)
	if meshes.size() > 0:
		var fm := meshes[0] as MeshInstance3D
		if fm and not ModelUtils.has_vertex_normals(fm):
			ModelUtils.generate_normals_for_all(model)
	PhoneHands.hide_from_himself(model)
	_hands.wear(model_path == KHEM_DIVE_MODEL)
	_fit_gear()

	var skels := model.find_children("*", "Skeleton3D", true)
	anim_player = AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	model.add_child(anim_player)
	var lib := load(anims_path) as AnimationLibrary
	if lib:
		anim_player.add_animation_library("", lib.duplicate())
		ModelUtils.set_animation_loops(anim_player)
		for once in ["ual1_Roll", "ual1_Drink"]:
			if anim_player.has_animation(once):
				anim_player.get_animation(once).loop_mode = Animation.LOOP_NONE
		_motion = RigMotion.of(anim_player, skels[0], mesh_root, model_path)
		_set_anim("ual1_Idle", 1.0)

	# Poses live on the skeleton, so they are rebuilt with every model.
	if not skels.is_empty():
		_feet = FootPlacer.on(skels[0], mesh_root)
		_feet.stepped.connect(_on_stepped)
		_diver = DiverPose.new()
		_diver.name = "DiverPose"
		_diver.influence = 1.0 if mode == Mode.SWIM else 0.0
		(skels[0] as Skeleton3D).add_child(_diver)
		_bubbles = BreathBubbles.from(skels[0], water_level)
		_pose_mod = PhotoPoseModifier.new()
		_pose_mod.name = "PhotoPose"
		_pose_mod.influence = 1.0 if _aiming else 0.0
		(skels[0] as Skeleton3D).add_child(_pose_mod)
		_pet_pose_mod = PetPoseModifier.new()
		_pet_pose_mod.name = "PetPose"
		_pet_pose_mod.stance = mesh_root
		_pet_pose_mod.influence = 0.0
		(skels[0] as Skeleton3D).add_child(_pet_pose_mod)
		_sit_mod = SitModifier.new()
		_sit_mod.influence = 0.0
		(skels[0] as Skeleton3D).add_child(_sit_mod)


func _fit_gear() -> void:
	if _outfit == KHEM_DIVE_MODEL:
		DiveGear.wear(mesh_root.get_child(-1), mode == Mode.SWIM)


## Play a clip with a smooth crossfade. `speed` is the playback rate.
func _set_anim(anim_name: String, speed: float = 1.0) -> void:
	if anim_player == null or not anim_player.has_animation(anim_name):
		return
	anim_player.speed_scale = speed
	if _current_anim == anim_name and anim_player.is_playing():
		return
	_current_anim = anim_name
	# Longer crossfade = soft weight shifts between idle/walk/jog, no snapping.
	anim_player.play(anim_name, 0.3)


## --- Seamless water entry/exit (amphibious open world) --------------------

func face(yaw: float) -> void:
	_yaw = yaw
	_yaw_before = yaw
	mesh_root.transform = SwimPose.lay(_yaw, _lie, _pitch, 0.0)


func face_toward(point: Vector3) -> void:
	var way := point - global_position
	face(atan2(-way.x, -way.z))


## Which way he is turned, whatever his body does. Forward is -Z.
func facing() -> Basis:
	return Basis(Vector3.UP, _yaw)


## Wetsuit and tank on at once, with the inventory in step.
func gear_up() -> void:
	_wetsuit = true
	if not GameManager.is_equipped("oxygen_tank"):
		GameManager.set_equipped("oxygen_tank", true)


func enter_water(geared := true) -> void:
	if mode == Mode.SWIM:
		return
	mode = Mode.SWIM
	_amphib_cd = 0.8
	if geared:
		gear_up()
	_change_outfit()
	_surfaced_triggered = false
	oxygen = oxygen_max
	oxygen_changed.emit(oxygen, oxygen_max)
	_dashing = false
	if _aiming:
		_exit_aim()
	var fell := -velocity.y
	_dive.start(velocity * 0.5, _yaw)
	velocity = _dive.velocity
	if fell > 2.0:
		_splash(clampf(fell / 9.0, 0.3, 1.0))
	camera_rotation.y = clampf(camera_rotation.y, -1.3, 1.2)


func exit_water() -> void:
	if mode == Mode.WALK:
		return
	mode = Mode.WALK
	_change_outfit()
	_awash = false
	_gasping = false
	_bubbles.breathe(false)
	_walk.start(_yaw, velocity)
	_shape.transform = UPRIGHT
	oxygen = oxygen_max
	oxygen_changed.emit(oxygen, oxygen_max)
	camera_rotation.y = clampf(camera_rotation.y, -1.3, 0.55)


## Puts him somewhere else at once while his picture glides after him.
func _set_down(at: Vector3) -> void:
	_slip += global_position - at
	global_position = at


func _splash(force: float) -> void:
	AudioManager.play_sfx_path("res://assets/audio/sfx/player/player_dive_splash.mp3", lerpf(-16.0, -4.0, force), 0.06)
	get_tree().call_group("sea_surface", "ripple", global_position, 0.25 + 0.5 * force)


## Land clothes or the diving suit, whichever he should be wearing now.
func _change_outfit() -> void:
	if _player_model_paths()[0] != _outfit:
		_swap_model()
	else:
		_fit_gear()


func _swap_model() -> void:
	for c in mesh_root.get_children():
		c.queue_free()
	anim_player = null
	_pose_mod = null
	_pet_pose_mod = null
	_current_anim = ""
	_load_character()


func set_active(on: bool) -> void:
	_active = on
	set_physics_process(on)
	visible = on
	if not on and _aiming:
		_exit_aim()
	if not on:
		_performing = false
		_consume_t = 0.0
	if on:
		GameManager.active_avatar = self
		if camera:
			camera.make_current()
		_current_interactable = null


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	# A blocking UI (pause/inventory/phone/shop/guitar picker) owns input.
	var menus := get_node_or_null("/root/Menus")
	if talking or (menus and menus.has_method("is_blocking") and menus.is_blocking()):
		return
	if _on_phone_page() and event is InputEventMouse and _touch_phone(event):
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if not Pointer.is_held():
			Pointer.hold()
		elif event.button_index == MOUSE_BUTTON_LEFT and _phone_mode == "camera" and _photo_cooldown <= 0.0:
			_take_photo()
		elif _phone_mode == "camera" and not _selfie and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(0.13)
		elif _phone_mode == "camera" and not _selfie and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(-0.13)
	if _phone_mode == "camera" and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_F:
		_flip_camera()
	if event is InputEventMouseMotion and Pointer.is_held():
		var turn: Vector2 = event.relative * mouse_sensitivity * Settings.mouse
		camera_rotation.x -= turn.x
		camera_rotation.y -= -turn.y if Settings.invert_y else turn.y
		var lo := -1.3
		var hi := 1.2 if mode == Mode.SWIM else 0.55
		camera_rotation.y = clamp(camera_rotation.y, lo, hi)
	if event.is_action_pressed("interact"):
		if _pet_t > 0.0:
			return
		if is_instance_valid(_current_interactable as Node) and _current_interactable.has_method("interact"):
			_current_interactable.interact(self)
		elif _performing:
			stop_performance()
		elif mode == Mode.WALK and _consume_t <= 0.0 and GameManager.is_equipped("guitar"):
			_open_guitar()
	if event.is_action_pressed("photo") and not _performing and _consume_t <= 0.0 and _pet_t <= 0.0:
		_toggle_aim()
	if event is InputEventKey and event.pressed and not event.echo \
		and event.keycode == KEY_V and not _performing and _consume_t <= 0.0 and _pet_t <= 0.0:
		toggle_wetsuit()
	if event.is_action_pressed("dash") and mode == Mode.WALK and not _dashing and not _performing and _consume_t <= 0.0 and _pet_t <= 0.0 and _dash_cd <= 0.0 and is_on_floor() and GameManager.stamina > 5.0:
		_start_dash()


func _start_dash() -> void:
	_dashing = true
	_dash_t = dash_duration
	_dash_cd = dash_cooldown
	_dash_dir = WalkMotion.heading(_yaw)
	GameManager.add_stamina(-STAMINA_DASH_COST)
	_set_anim("ual1_Roll", 1.3)
	AudioManager.play_sfx_path(Footing.sound(Footing.SOUND[_underfoot()]), -10.0, 0.1)


## --- Phone (camera & map apps): real device, real hands, diegetic screen ---

const INTERACT_REACH := 4.2
const PHONE_SCALE := 1.35
## Where the phone is held, seen from his eyes.
const HOLD_CAMERA := Vector3(0.0, -0.02, -0.38)
const HOLD_PAGE := Vector3(0.0, -0.004, -0.30)
const HOLD_SELFIE := Vector3(0.0, -0.05, -0.50)

func _toggle_aim() -> void:
	if _phone_mode != "":
		_lower_phone()
	else:
		# Right-click raises the phone to its HOME screen (GTA-style). You then
		# tap the Camera app to start shooting, Map to open the map, etc.
		_raise_phone("home")


## "", "camera", or the page the phone was raised to.
func _on_phone_page() -> bool:
	return _phone_mode != "" and _phone_mode != "camera"


## Something on the phone was tapped that needs more than the phone.
func _on_phone_app(app: String) -> void:
	match app:
		"camera":
			_raise_phone("camera")
		"species":
			_lower_phone()
			Menus._switch("collection")
		"game settings":
			_lower_phone()
			Menus._switch("settings")


func _on_call_answered(contact: Dictionary) -> void:
	_lower_phone()
	Story.converse(contact["id"], contact["name"], PackedStringArray([contact["line"]]))


## Public — the M key (menus autoload) routes here: Khem physically pulls the
## phone up and the MAP app opens on its 3D screen.
func toggle_phone_map() -> void:
	if _on_phone_page():
		_lower_phone()
	elif not _performing and _consume_t <= 0.0 and _pet_t <= 0.0:
		_raise_phone("map")


func _raise_phone(pmode: String) -> void:
	if _performing or _consume_t > 0.0 or _pet_t > 0.0:
		return
	var was := _phone_mode
	_phone_mode = pmode
	_aiming = true
	_selfie = false
	if _dashing:
		_dashing = false
	if _phone:
		_phone.activate(pmode)
	_update_aim_rig(0.0)   # place the phone BEFORE the first visible frame
	if was == "":
		_tween_pose(1.0)
	_apply_phone_camera()
	if _on_phone_page():
		Pointer.release()
	else:
		Pointer.hold()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("set_camera_mode"):
		hud.set_camera_mode(true, pmode)
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -12.0)


func _lower_phone() -> void:
	if _phone_mode == "":
		return
	_phone_mode = ""
	_aiming = false
	_selfie = false
	if _phone:
		_phone.deactivate()
	_tween_pose(0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(camera, "position:x", 0.0, 0.22)
	tw.tween_property(camera, "position:z", 0.0, 0.22)
	tw.tween_property(camera, "fov", 62.0, 0.22)
	Pointer.hold()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("set_camera_mode"):
		hud.set_camera_mode(false)


func refill_oxygen() -> void:
	_surfaced_triggered = false
	oxygen = oxygen_max
	oxygen_changed.emit(oxygen, oxygen_max)


func put_phone_away() -> void:
	_lower_phone()


## Legacy call sites (water entry, eating, performances) still use this name.
func _exit_aim() -> void:
	_lower_phone()


## Main-camera framing per phone mode — the phone fills a healthy chunk of
## the view and the world stays visible around it.
func _apply_phone_camera() -> void:
	var tw := create_tween().set_parallel(true)
	if _on_phone_page():
		tw.tween_property(spring_arm, "spring_length", 0.12, 0.25)
		tw.tween_property(camera_pivot, "position:y", 1.56, 0.25)
		tw.tween_property(camera, "position:x", 0.0, 0.25)
		tw.tween_property(camera, "position:z", 0.0, 0.25)
		tw.tween_property(camera, "fov", 50.0, 0.25)
	elif _phone_mode == "camera" and _selfie:
		tw.tween_property(spring_arm, "spring_length", 0.0, 0.25)
		tw.tween_property(camera_pivot, "position:y", 1.58, 0.25)
		tw.tween_property(camera, "position:x", 0.0, 0.25)
		tw.tween_property(camera, "position:z", 0.0, 0.25)
		tw.tween_property(camera, "fov", 55.0, 0.25)
	else:
		# First-person view for normal photo mode
		tw.tween_property(spring_arm, "spring_length", 0.10, 0.25)
		tw.tween_property(camera_pivot, "position:y", 1.58, 0.25)
		tw.tween_property(camera, "position:x", 0.0, 0.25)
		tw.tween_property(camera, "position:z", 0.0, 0.25)
		tw.tween_property(camera, "fov", 55.0, 0.25)


func _flip_camera() -> void:
	if _phone_mode != "camera":
		return
	_selfie = not _selfie
	if _phone:
		_phone.set_selfie(_selfie)
	_apply_phone_camera()
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -10.0)


func _set_zoom(delta_zoom: float) -> void:
	_zoom01 = clampf(_zoom01 + delta_zoom, 0.0, 1.0)
	if _phone:
		_phone.set_zoom01(_zoom01)


func _tween_pose(v: float) -> void:
	if _pose_mod == null:
		return
	create_tween().tween_property(_pose_mod, "influence", v, 0.28)


## Where the cursor touches the phone's glass, in screen pixels, or (-1, -1).
func _phone_pixel(cursor: Vector2) -> Vector2:
	var glass: Transform3D = _phone.global_transform
	var hit: Variant = Plane(glass.basis.z.normalized(), glass.origin).intersects_ray(
		camera.project_ray_origin(cursor), camera.project_ray_normal(cursor))
	return Vector2(-1, -1) if hit == null else _phone.screen_to_pixel(glass.affine_inverse() * hit)


## Taps, scrolling and dragging on the 3D screen reach the phone's own buttons.
func _touch_phone(event: InputEventMouse) -> bool:
	var at := _phone_pixel(get_viewport().get_mouse_position())
	if at.x < 0.0:
		return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventMouseMotion:
		_phone.push_screen_hover(at, event.button_mask & MOUSE_BUTTON_MASK_LEFT)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_phone.push_screen_input(at, event.pressed)
		if event.pressed:
			_tap_t = 0.18   # little finger-press dip on the right hand
			AudioManager.play_sfx_path(GameManager.SFX_CLICK, -14.0)
	elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_phone.push_screen_scroll(at, event.button_index)
	else:
		return false
	return true


## Per-frame while the phone is up: pin the prop in front of the view, feed
## the arm IK its grip targets, and stream detections to the PHONE SCREEN.
func _update_aim_rig(delta: float) -> void:
	var rate := 4.5 if _phone_mode != "" else 6.0
	_raised = 1.0 if Settings.reduced_motion and _phone_mode != "" else move_toward(_raised, 1.0 if _phone_mode != "" else 0.0, rate * delta)
	_phone.visible = _raised > 0.0
	_hands.visible = _phone.visible
	if _raised <= 0.0 and _phone_mode == "":
		return
	var cb := camera.global_transform.basis
	var off := HOLD_CAMERA
	if _on_phone_page():
		off = HOLD_PAGE
	elif _selfie:
		off = HOLD_SELFIE
	_held = off if _raised < 0.05 else _held.lerp(off, 1.0 - exp(-16.0 * delta))
	var facing := Basis.looking_at(cb * off, cb.y) if _selfie else cb
	var sunk := PhoneHands.POCKET * pow(1.0 - _raised, 3.0)
	var anchor := Transform3D(facing, camera.global_position + cb * (_held + sunk))
	var pscale := PHONE_SCALE
	_phone.global_transform = Transform3D(anchor.basis.scaled(Vector3.ONE * pscale), anchor.origin)
	_hands.global_transform = anchor
	_hands.hold(_selfie, sin(PI * clampf(_tap_t / 0.18, 0.0, 1.0)))
	if _phone_mode == "":
		return

	# Khem faces the view direction (first person) for BOTH photo and selfie —
	# he never turns around. In selfie the front lens simply films his face onto
	# the screen, so you see yourself only inside the phone.
	var fwd := -cb.z
	fwd.y = 0.0
	if fwd.length() > 0.05:
		var yaw := atan2(-fwd.x, -fwd.z)
		_yaw = lerp_angle(_yaw, yaw, 9.0 * delta) if delta > 0.0 else yaw
	# Feed the selfie lens Khem's face position so the screen frames his face.
	if _phone_mode == "camera" and _selfie and _phone.has_method("set_selfie_target"):
		_phone.set_selfie_target(mesh_root.global_position + Vector3(0, 1.5, 0))

	if _pose_mod:
		if _phone_mode == "camera" and _selfie:
			# One-handed selfie: RIGHT hand grips the RIGHT edge.
			_pose_mod.right_only = true
			_pose_mod.right_target = anchor * Vector3(0.05, -0.12, -0.05)
			_pose_mod.right_grip_dir = anchor.basis * Vector3(-0.4, 0.2, -0.6)
			_pose_mod.right_pole = anchor * Vector3(0.4, -0.4, 0.1)
		else:
			_pose_mod.right_only = false
			# Portrait phone: both hands grip near the bottom half - the reliable,
			# natural two-handed hold (validated by tests/phone_grip_solve.gd).
			var gx := 0.058 * pscale
			var dip := 0.012 * sin(PI * clampf(_tap_t / 0.18, 0.0, 1.0))
			var low := -0.075 if _on_phone_page() else -0.05
			_pose_mod.right_target = anchor * Vector3(gx, low - dip, -0.03)
			_pose_mod.left_target = anchor * Vector3(-gx, low, -0.03)
			_pose_mod.right_grip_dir = anchor.basis * Vector3(-0.4, -0.1, -0.9)
			_pose_mod.left_grip_dir = anchor.basis * Vector3(0.4, -0.1, -0.9)
			_pose_mod.right_pole = anchor * Vector3(0.42, -0.46, 0.06)
			_pose_mod.left_pole = anchor * Vector3(-0.42, -0.46, 0.06)

	if _phone_mode == "camera":
		_update_detections()


## Everything the phone LENS can see gets a bracket + tag drawn on the
## phone's screen (diegetic — nothing floats over the world).
func _update_detections() -> void:
	if _phone == null:
		return
	var lens: Camera3D = _phone.get_lens()
	if lens == null:
		return
	var vps: Vector2 = _phone.vp_size()
	var items: Array = []
	var lens_fwd := -lens.global_transform.basis.z
	var thresh := 0.82 if GameManager.companion_photo_bonus() else 0.9
	for f in _photo_subjects():
		var to_f := f.global_position - lens.global_position
		var dist := to_f.length()
		if dist > _photo_reach(f) + 4.0 or dist < 0.4:
			continue
		var d := lens_fwd.dot(to_f.normalized())
		if d < 0.45 or lens.is_position_behind(f.global_position):
			continue
		var sp := lens.unproject_position(f.global_position)
		if sp.x < -30.0 or sp.x > vps.x + 30.0 or sp.y < -30.0 or sp.y > vps.y + 30.0:
			continue
		var sid := String(f.get_species_id())
		items.append({
			"pos": sp,
			"size": clampf(300.0 / maxf(dist, 1.0), 20.0, 92.0),
			"id": sid,
			"known": GameManager.is_discovered(sid),
			"name": _subject_name(sid),
			"lock": d > thresh and dist <= _photo_reach(f),
		})
	_phone.update_detections(items)


## Called by AmbientAnimal only after the player presses the normal interact
## button. The distance guard makes the hand contact honest: Khem cannot pet a
## cat from the broad generic interaction scan on the other side of a path.
func start_pet_interaction(animal: Node3D, kind: String, duration: float) -> bool:
	if mode != Mode.WALK or _performing or _consume_t > 0.0 or animal == null:
		return false
	if global_position.distance_to(animal.global_position) > PET_REACH_DISTANCE:
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			hud.show_toast("Move closer so Khem can reach the pet.", Color(1.0, 0.78, 0.45))
		return false
	# Move only the final fraction of a metre into a consistent, face-to-face
	# contact position. This prevents the IK from trying to compensate for a
	# player who pressed E from the edge of the interaction prompt.
	var toward_player := global_position - animal.global_position
	toward_player.y = 0.0
	if toward_player.length_squared() < 0.0001:
		toward_player = WalkMotion.heading(_yaw)
	else:
		toward_player = toward_player.normalized()
	var desired_distance := 0.62 if String(animal.get("species")) == "cat" else 0.86
	var contact_position := animal.global_position + toward_player * desired_distance
	contact_position.y = global_position.y
	var approach := contact_position - global_position
	approach.y = 0.0
	if approach.length() > PET_MAX_AUTO_APPROACH:
		var approach_hud := get_tree().get_first_node_in_group("hud")
		if approach_hud and approach_hud.has_method("show_toast"):
			approach_hud.show_toast("Move a little closer to pet safely.", Color(1.0, 0.78, 0.45))
		return false
	if _aiming:
		_exit_aim()
	_dashing = false
	_running_now = false
	velocity.x = 0.0
	velocity.z = 0.0
	if approach.length_squared() > 0.0001:
		var approach_tween := create_tween()
		approach_tween.set_trans(Tween.TRANS_QUAD)
		approach_tween.set_ease(Tween.EASE_OUT)
		approach_tween.tween_property(self, "global_position", contact_position, 0.16)
	_pet_target = animal
	_pet_kind = kind
	_pet_duration = maxf(duration, 0.2)
	_pet_t = _pet_duration
	if kind == "feed":
		_show_held_item("pet_treat", false, _pet_duration - 0.08)
	_set_anim("ual1_Sitting_Idle", 1.0)
	return true


func _update_pet_pose(delta: float) -> void:
	var active := _pet_t > 0.0 and is_instance_valid(_pet_target)
	if not active:
		_pet_target = null
		_pet_kind = ""
		if _pet_pose_mod:
			_pet_pose_mod.influence = move_toward(_pet_pose_mod.influence, 0.0, 8.0 * delta)
		return
	if _pet_pose_mod == null:
		return

	var head_position := _pet_target.global_position + Vector3.UP * 0.4
	if _pet_target.has_method("get_pet_head_position"):
		var reported_head: Variant = _pet_target.call("get_pet_head_position")
		if reported_head is Vector3:
			head_position = reported_head
	var to_pet := head_position - global_position
	to_pet.y = 0.0
	if to_pet.length_squared() < 0.0001:
		to_pet = WalkMotion.heading(_yaw)
	else:
		to_pet = to_pet.normalized()
	# Turned a little past it, so the animal is on the side of the lowered knee.
	_yaw = lerp_angle(_yaw, atan2(-to_pet.x, -to_pet.z) + PET_OPEN_SIDE, minf(1.0, 10.0 * delta))

	var right := facing().x
	var progress := clampf(1.0 - _pet_t / maxf(_pet_duration, 0.01), 0.0, 1.0)
	var hand_offset := Vector3.ZERO
	if _pet_kind == "feed":
		# Hold the treat just above the muzzle while the animal lowers its head.
		hand_offset = Vector3.UP * 0.035 - to_pet * 0.025 + right * 0.085
	else:
		# Two short strokes over the crown: sideways motion is intentionally
		# small, so the hand never appears to pass through a tiny cat head.
		var stroke := sin(progress * TAU * 2.0)
		hand_offset = Vector3.UP * (0.105 + 0.028 * cos(progress * TAU * 2.0)) - to_pet * 0.08 + right * (0.105 + stroke * 0.045)
	_pet_pose_mod.hand_target = head_position + hand_offset
	_pet_pose_mod.hand_grip_dir = to_pet + Vector3.DOWN * 0.5
	_pet_pose_mod.elbow_pole = global_position + Vector3.UP * 0.76 + right * 0.38 + to_pet * 0.18
	_pet_pose_mod.influence = move_toward(_pet_pose_mod.influence, 1.0, 9.0 * delta)


func _physics_process(delta: float) -> void:
	camera_pivot.rotation.x = camera_rotation.y
	camera_pivot.rotation.y = camera_rotation.x
	_tap_t = max(0.0, _tap_t - delta)
	_photo_cooldown = max(0.0, _photo_cooldown - delta)
	_dash_cd = max(0.0, _dash_cd - delta)
	_consume_t = max(0.0, _consume_t - delta)
	_pet_t = max(0.0, _pet_t - delta)
	_amphib_cd = max(0.0, _amphib_cd - delta)
	_tank_warn_cd = max(0.0, _tank_warn_cd - delta)
	_update_pet_pose(delta)

	if mode == Mode.WALK:
		_process_walk(delta)
	else:
		_process_swim(delta)

	_carry_body(delta)
	_carry_view(delta)
	_update_aim_rig(delta)
	camera.cull_mask = PhoneHands.eyes(camera.global_position.distance_to(global_position + _slip + Vector3.UP * 1.58))
	_scan_interactables()
	_update_animation()


## Where the stick points, seen through the camera.
func _wished_way() -> Vector3:
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return camera_pivot.global_basis * Vector3(stick.x, 0.0, stick.y)


func _process_walk(delta: float) -> void:
	var grounded := is_on_floor()
	if not grounded:
		velocity.y -= gravity * delta
	if _dashing:
		_roll(delta)
		return
	var busy := _consume_t > 0.0 or _performing or _pet_t > 0.0 or talking
	if not busy and grounded and Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var wish := Vector3.ZERO if busy else _wished_way()
	wish = Vector3(wish.x, 0.0, wish.z).normalized()
	var depth := _water_top() - global_position.y if amphibious else -1.0
	if not _wetsuit:
		wish = _mind_the_deep(wish, depth)
	_running_now = wish != Vector3.ZERO and _wants_to_run()
	GameManager.add_stamina((-STAMINA_RUN_DRAIN if _running_now else STAMINA_REGEN) * delta)
	if not _aiming:
		camera.fov = lerpf(camera.fov, 66.0 if _running_now and not Settings.reduced_motion else 62.0, 4.0 * delta)

	var top := (run_speed if _running_now else walk_speed) * wish.length() * Footing.pace(_underfoot(), depth)
	_walk.facing = _yaw
	var way := _walk.step(wish, top, _both_feet_down(), delta)
	_yaw = _walk.facing
	velocity = Vector3(way.x, velocity.y, way.z)
	move_and_slide()
	_walk.blocked(get_real_velocity())
	_feet.standing = is_on_floor() and _pet_t <= 0.0 and not _performing
	if amphibious and _amphib_cd <= 0.0 and _water_top() - global_position.y > SWIM_AT:
		enter_water(_wetsuit)


func _roll(delta: float) -> void:
	_dash_t -= delta
	var pace := lerpf(run_speed, dash_speed, clampf(_dash_t / dash_duration, 0.0, 1.0))
	velocity = Vector3(_dash_dir.x * pace, velocity.y, _dash_dir.z * pace)
	_feet.standing = false
	move_and_slide()
	if _dash_t <= 0.0:
		_dashing = false
		_walk.start(_yaw, velocity)


## Once out of breath he has to recover a little before he can run again, or
## holding the key at zero would flicker between two gaits.
func _wants_to_run() -> bool:
	if GameManager.stamina <= 0.5:
		_sprint_ok = false
	elif GameManager.stamina >= 12.0:
		_sprint_ok = true
	return _sprint_ok and Input.is_action_pressed("sprint")


## In street clothes the sea lets him in to the waist and no further.
func _mind_the_deep(wish: Vector3, depth: float) -> Vector3:
	var limit := smoothstep(0.50, 0.78, depth)
	if limit <= 0.0 or wish == Vector3.ZERO:
		return wish
	var here := _bed_y(global_position)
	var downhill := Vector3(here - _bed_y(global_position + Vector3.RIGHT * 0.5), 0.0, here - _bed_y(global_position + Vector3.BACK * 0.5)).normalized()
	var into := wish.dot(downhill)
	if into <= 0.0:
		return wish
	if limit > 0.7:
		_warn("Too deep for street clothes. Suit up first: V, or the tank in your bag.")
	return wish - downhill * into * limit


func _warn(text: String) -> void:
	if _tank_warn_cd > 0.0:
		return
	_tank_warn_cd = 4.0
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.show_toast(text, Color(1.0, 0.75, 0.4))


func _water_top() -> float:
	return water_level + Sea.height(global_position.x, global_position.z)


func _bed_y(at: Vector3) -> float:
	return get_parent().get_island_ground_y(at) if get_parent().has_method("get_island_ground_y") else -INF


func _underfoot() -> Footing.Kind:
	var hit := _look_down(global_position + Vector3.UP * 0.4, 0.9)
	return Footing.kind(hit.get("collider"), get_parent(), global_position)


func _look_down(from: Vector3, reach: float) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, 1))


## The moments of a stride in which a walker can simply stop.
func _both_feet_down() -> bool:
	if anim_player == null or not RigMotion.STANCE.has(_current_anim):
		return true
	return fposmod(anim_player.current_animation_position / anim_player.current_animation_length, 0.5) < 0.13


func _on_stepped(left: bool, at: Vector3, normal: Vector3, on: Object) -> void:
	if is_instance_valid(Tread.here):
		Tread.here.step(left, at, normal, on, _yaw, Tread.Sole.SHOE, 4.0 if _running_now else 0.0, true)


func _process_swim(delta: float) -> void:
	_silt_rest = maxf(_silt_rest - delta, 0.0)
	var water := Sea.current(global_position)
	var above := global_position.y - (_water_top() - SwimPose.draft(_dive.pace(water)))
	var wish := Vector3.ZERO if talking else _wished_way().limit_length(1.0)
	var rise := 0.0 if talking else Input.get_axis("descend", "jump")
	var hard := Input.is_action_pressed("sprint")
	if _gasping:
		wish = Vector3.UP
		hard = true
	elif not _wetsuit:
		if rise < 0.0:
			_warn("Your clothes keep you up. Climb out and suit up (V) to dive.")
		rise = maxf(rise, 0.0)
	_awash = above > -AWASH and rise >= 0.0 and (wish.y > -0.42 or not _wetsuit)
	if _awash:
		wish = Vector3(wish.x, 0.0, wish.z).normalized() if wish.length() > 0.05 else Vector3.ZERO

	if _phone_mode != "":
		velocity = _dive.scull(wish, WalkMotion.heading(camera_rotation.x), rise, water, delta)
	else:
		velocity = _dive.step(wish, hard, rise, water, delta)
	if _awash:
		velocity = _dive.ride(above, delta)
	elif above > 0.0:
		velocity.y -= WalkMotion.GRAVITY * delta
	var before := velocity
	move_and_slide()
	_dive.velocity = velocity
	_touch_bottom(before)
	_fin_wash()
	if _phone_mode == "" and Vector2(_dive.heading.x, _dive.heading.z).length() > 0.15:
		_yaw = atan2(-_dive.heading.x, -_dive.heading.z)

	if amphibious and _amphib_cd <= 0.0 and _can_stand():
		_set_down(Vector3(global_position.x, _bed_y(global_position) + 0.02, global_position.z))
		exit_water()
		_amphib_cd = 1.0
		return
	_breathe(delta)


func _can_stand() -> bool:
	var bed := _bed_y(global_position)
	if _water_top() - bed > STAND_AT or global_position.y - bed > 0.6:
		return false
	var room := PhysicsShapeQueryParameters3D.new()
	var man := CapsuleShape3D.new()
	man.height = TALL - 0.1
	man.radius = WIDE - 0.05
	room.shape = man
	room.transform = Transform3D(Basis(), Vector3(global_position.x, bed + TALL * 0.5 + 0.12, global_position.z))
	room.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty()


## Landing on the bottom raises the sand that lies there.
func _touch_bottom(coming: Vector3) -> void:
	for i in get_slide_collision_count():
		var touch := get_slide_collision(i)
		if touch.get_normal().y < 0.6 or _silt_rest > 0.0 or coming.length() < 0.45:
			continue
		if Footing.kind(touch.get_collider(), get_parent(), touch.get_position()) in [Footing.Kind.SAND, Footing.Kind.WET_SAND]:
			_silt_rest = 0.45
			_stir(touch.get_position(), coming * 0.35, clampf(coming.length() / 2.6, 0.3, 1.0))


## Each sweep of the fins is heard, and close to the bottom it stirs it up.
func _fin_wash() -> void:
	var sweeping := _dive.sweep() > 0.35
	if sweeping and not _swept and not _awash:
		AudioManager.play_sfx_path(Footing.sound("fin", 3), -24.0 + 7.0 * _dive.effort, 0.08)
		var fins := mesh_root.global_position
		var bed := _look_down(fins, STIRS_WITHIN)
		if not bed.is_empty() and Footing.kind(bed["collider"], get_parent(), bed["position"]) in [Footing.Kind.SAND, Footing.Kind.WET_SAND]:
			var near := 1.0 - fins.distance_to(bed["position"]) / STIRS_WITHIN
			_stir(bed["position"], -_dive.heading * 0.8, 0.3 + 0.5 * near + 0.2 * _dive.effort)
	_swept = sweeping


func _stir(at: Vector3, push: Vector3, strength: float) -> void:
	get_tree().call_group("silt", "stir", at, push, strength)


## Air: free at the surface, counted below it. In the open bay he saves himself
## when it runs out. At the wreck the dive ends.
func _breathe(delta: float) -> void:
	if _awash and amphibious:
		_gasping = false
		oxygen = minf(oxygen_max, oxygen + delta * 7.0)
	else:
		oxygen = maxf(0.0, oxygen - delta * GameManager.oxygen_drain)
	oxygen_changed.emit(oxygen, oxygen_max)
	if oxygen <= 18.0 and not _surfaced_triggered:
		_beep += delta
		if _beep >= 1.4:
			_beep = 0.0
			AudioManager.play_sfx_path(GameManager.SFX_OXY_LOW, -4.0)
	if oxygen <= 0.0:
		if amphibious:
			_gasping = true
		elif not _surfaced_triggered:
			_surfaced_triggered = true
			forced_surface.emit()

	if _dive.exhaling != _breathed_out:
		_breathed_out = _dive.exhaling
		if not _awash:
			AudioManager.play_sfx_path(Footing.sound("breathe_out", 3) if _breathed_out else Footing.sound("breathe_in", 2), -25.0, 0.05)
	_bubbles.breathe(_breathed_out and not _awash)


## Turns his weight into a pose: which way he leans, lies and looks.
func _carry_body(delta: float) -> void:
	var afloat := mode == Mode.SWIM
	var stretched := afloat and _phone_mode == "" and not talking and (not _awash or _dive.pace(Vector3.ZERO) > 0.7)
	_lie = move_toward(_lie, 1.0 if stretched else 0.0, 1.7 * delta)
	_slip *= exp(-(3.2 if _lie > 0.05 else 7.0) * delta)
	var spun := wrapf(_yaw - _yaw_before, -PI, PI) / maxf(delta, 0.001)
	_yaw_before = _yaw
	_turning = lerpf(_turning, clampf(spun * 0.4, -1.0, 1.0) if afloat else 0.0, 1.0 - exp(-4.0 * delta))
	var nose := asin(clampf(_dive.heading.y, -1.0, 1.0)) if afloat else 0.0
	_pitch = lerpf(_pitch, maxf(nose, SwimPose.BREAST_UP) if _awash else nose, 1.0 - exp(-6.0 * delta))
	if afloat:
		_walk.lean = _walk.lean.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
		_feet.standing = false
	mesh_root.transform = SwimPose.lay(_yaw, _lie, _pitch, _turning, _walk.lean)
	_shape.transform = mesh_root.transform * UPRIGHT if afloat else UPRIGHT
	mesh_root.position += _slip

	_diver.influence = move_toward(_diver.influence, 1.0 if afloat else 0.0, 3.0 * delta)
	_diver.phase = _dive.phase
	_diver.effort = _dive.effort
	_diver.breath = _dive.breath
	_diver.treading = 1.0 - _lie
	_diver.lying = _lie
	_diver.turning = _turning


func _carry_view(delta: float) -> void:
	_drift = _drift.lerp(velocity, 1.0 - exp(-1.3 * delta))
	var pull := _drift - velocity if mode == Mode.SWIM and _phone_mode == "" else Vector3.ZERO
	_lag = ((_lag + pull * delta) * exp(-1.6 * delta)).limit_length(0.4)
	camera_pivot.position.x = _lag.x + _slip.x
	camera_pivot.position.z = _lag.z + _slip.z
	spring_arm.position.y = _lag.y + _slip.y
	if _phone_mode == "":
		var settle := 1.0 - exp(-7.0 * delta)
		camera_pivot.position.y = lerpf(camera_pivot.position.y, lerpf(camera_height, SWIM_EYE, _lie), settle)
		spring_arm.spring_length = lerpf(spring_arm.spring_length, _view_length(), settle)


## How far back the view may go. A diver is not watched from the air above him.
func _view_length() -> float:
	var climbs := -sin(camera_rotation.y)
	var room := _water_top() - 0.45 - spring_arm.global_position.y
	if mode != Mode.SWIM or _awash or room < 0.3 or climbs < 0.02:
		return camera_distance
	return clampf(room / climbs, 1.8, camera_distance)


func _update_animation() -> void:
	if anim_player == null:
		return
	if _pet_t > 0.0:
		_set_anim("ual1_Sitting_Idle", 1.0)
		return
	if _consume_t > 0.0:
		_set_anim("ual1_Drink", 1.0)
		return
	if _performing:
		_set_anim(_perform_anim, 1.0)
		return
	if mode == Mode.WALK:
		var planar := Vector2(velocity.x, velocity.z).length()
		if _dashing:
			_set_anim("ual1_Roll", 1.3)
		elif not is_on_floor() and velocity.y > 0.5:
			_set_anim("ual1_Jump", 1.0)
		elif planar > 0.4:
			var gait := _motion.clip_for(planar)
			_set_anim(gait, _motion.rate_for(gait, planar))
		else:
			_set_anim("ual1_Idle", 1.0)
	else:
		_set_anim("ual1_Idle", 1.0)


## Picks what E would use: near Khem, and rather what the player looks at than
## what happens to stand behind him.
func _scan_interactables() -> void:
	var nearest: Node = null
	var look := Vector2(camera.global_basis.z.x, camera.global_basis.z.z).normalized() * -1.0
	var best := INF
	for thing: Node3D in get_tree().get_nodes_in_group("interactable"):
		var way := thing.global_position - global_position
		if way.length() > INTERACT_REACH:
			continue
		var aside := 1.0 - look.dot(Vector2(way.x, way.z).normalized())
		var score := way.length() + aside * 2.0
		if score < best:
			best = score
			nearest = thing
	if nearest != _current_interactable:
		_current_interactable = nearest
		if nearest and nearest.has_method("get_prompt"):
			interact_prompt.emit(nearest.get_prompt())
		else:
			interact_prompt.emit("")


func _take_photo() -> void:
	_photo_cooldown = 0.5
	AudioManager.play_sfx_path(GameManager.SFX_SHUTTER, -3.0)
	# Capture through the PHONE LENS (front or back), not the main camera.
	var shot_cam: Camera3D = camera
	if _phone and _phone.get_lens() != null:
		shot_cam = _phone.get_lens()
	if shot_cam == null:
		return
	var cam_pos := shot_cam.global_position
	var cam_fwd := -shot_cam.global_transform.basis.z
	var best: Node3D = null
	# Taro the photographer makes framing more forgiving (wider capture cone).
	var best_dot := 0.82 if GameManager.companion_photo_bonus() else 0.9
	for subject in _photo_subjects():
		var way := subject.global_position - cam_pos
		if way.length() > _photo_reach(subject) or way.length() < 0.5:
			continue
		var d := cam_fwd.dot(way.normalized())
		if d > best_dot:
			best_dot = d
			best = subject
	if best == null:
		photo_result.emit("", false, "")
		if _phone:
			_phone.show_result({})
		return
	var sid: String = best.get_species_id()
	if StoryTable.SUBJECTS.has(sid):
		var subject: Dictionary = StoryTable.SUBJECTS[sid]
		if _phone:
			_phone.show_result({"id": sid, "new": true, "name": subject["name"], "fact": subject["note"], "bonus": 0})
		best.on_photographed()
		return
	var is_new := GameManager.record_photo(sid)
	best.on_photographed()
	photo_result.emit(sid, is_new, GameManager.species_name(sid))
	# The result banner on the phone's own screen: the real name and field notes.
	if _phone:
		var info := GameManager.species_info(sid)
		_phone.show_result({
			"id": sid,
			"new": is_new,
			"name": GameManager.species_name(sid),
			"latin": String(info.get("latin", "")),
			"fact": String(info.get("fact", "")),
			"bonus": (10 if is_new else 2) + (5 if GameManager.companion_photo_bonus() else 0),
		})


## Sea animals, and whatever the story wants a picture of. Anything in these
## groups answers get_species_id() and on_photographed().
func _photo_subjects() -> Array[Node3D]:
	var subjects: Array[Node3D] = []
	for group in ["fish", "photo_subject"]:
		for node in get_tree().get_nodes_in_group(group):
			subjects.append(node as Node3D)
	return subjects


func _photo_reach(subject: Node3D) -> float:
	return StoryTable.SUBJECTS.get(subject.get_species_id(), {}).get("reach", 22.0)


func _subject_name(id: String) -> String:
	return StoryTable.SUBJECTS[id]["name"] if StoryTable.SUBJECTS.has(id) else GameManager.species_name(id)


## --- Eating / drinking ---------------------------------------------------

func consume_item(item_id: String) -> void:
	if mode != Mode.WALK or _consume_t > 0.0 or _performing or _pet_t > 0.0:
		return
	var info := GameManager.consume(item_id)
	if not info.get("ok", false):
		return
	var drink: bool = bool(info.get("drink", false))
	_consume_t = 1.4
	if _aiming:
		_exit_aim()
	_set_anim("ual1_Drink", 1.0)
	_show_held_item(item_id, drink)
	AudioManager.play_sfx_path(GameManager.SFX_DRINK if drink else GameManager.SFX_EAT, -2.0, 0.08)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		var verb := "Drinking " if drink else "Eating "
		hud.show_toast(verb + String(info.get("name", "")) + "  +%d stamina" % int(info.get("restore", 0)), Color(0.7, 1.0, 0.7))


## A real item appears IN KHEM'S HAND while he eats/drinks — a bone-attached
## prop (bottle/cup/fruit coloured per item), freed when the bite is done.
func _show_held_item(item_id: String, drink: bool, visible_for: float = 1.5) -> void:
	var skels := mesh_root.find_children("*", "Skeleton3D", true)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	var idx := skel.find_bone("RightHand")
	if idx < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "RightHand"
	skel.add_child(att)
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.4
	match item_id:
		"water":
			mat.albedo_color = Color(0.5, 0.8, 1.0, 0.85)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"beer":
			mat.albedo_color = Color(0.85, 0.6, 0.2)
		"cocktail":
			mat.albedo_color = Color(1.0, 0.4, 0.6)
		_:
			mat.albedo_color = Color(1.0, 0.7, 0.25)   # fruit / food
	if drink:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.03
		cyl.height = 0.16
		mi.mesh = cyl
	else:
		var sph := SphereMesh.new()
		sph.radius = 0.055
		sph.height = 0.11
		mi.mesh = sph
	mi.material_override = mat
	mi.position = Vector3(0, 0.07, 0.02)   # nestled in the palm
	att.add_child(mi)
	get_tree().create_timer(visible_for).timeout.connect(func():
		if is_instance_valid(att):
			att.queue_free())


## --- Performances (guitar busking, karaoke singing) ----------------------

func start_performance(anim_name: String) -> void:
	if mode != Mode.WALK:
		return
	if _aiming:
		_exit_aim()
	_performing = true
	_perform_anim = anim_name
	_set_anim(anim_name, 1.0)


## Sits on the surface at `seat` looking along `yaw`. Physics rests meanwhile,
## or the capsule would be pushed out of the bench it touches.
func sit_on(seat: Vector3, yaw: float, floor_y: float) -> void:
	velocity = Vector3.ZERO
	set_physics_process(false)
	start_performance(RigMotion.SIT)
	var hips := _motion.seat_hips
	var spot := Vector3(seat.x, floor_y, seat.z) - Basis(Vector3.UP, yaw) * Vector3(hips.x, 0.0, hips.z)
	_sit_mod.lift = seat.y - floor_y + ActorRig.FLESH - hips.y
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "global_position", spot, 0.35)
	tween.tween_property(_sit_mod, "influence", 1.0, 0.45)
	tween.tween_property(mesh_root, "rotation:y", mesh_root.rotation.y + angle_difference(mesh_root.rotation.y, yaw), 0.35)


func is_performing() -> bool:
	return _performing


func stop_performance() -> void:
	if not _performing:
		return
	_performing = false
	if _sit_mod:
		_sit_mod.influence = 0.0
	if _guitar_hold:
		_guitar_hold.queue_free()
		_guitar_hold = null
	face(mesh_root.rotation.y)
	set_physics_process(_active)
	var menus := get_node_or_null("/root/Menus")
	if menus and menus.has_method("close_guitar"):
		menus.close_guitar()


func _open_guitar() -> void:
	start_performance(RigMotion.SIT)
	var skeleton := mesh_root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_guitar_hold = GuitarHold.give(mesh_root, skeleton, _motion.seat_hips)
	VenueUtils.stool(_guitar_hold.get_parent(), _motion.seat_hips - Vector3.UP * ActorRig.FLESH, _guitar_hold)
	AudioManager.play_sfx_path(GameManager.SFX_GUITAR, -4.0)
	var menus := get_node_or_null("/root/Menus")
	if menus and menus.has_method("open_guitar"):
		menus.open_guitar(self)
