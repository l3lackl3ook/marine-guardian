class_name DiveBuddy
extends CharacterBody3D

## The dive buddy Khem chose. On land walks a route around things at his pace,
## wades in and swims at his shoulder at sea, and rides pillion on the jet ski.

const NEAR := 1.8
const FAR := 2.9
const LOST_AFTER := 3.0
const LOST_AT := 26.0
## Water depth at which wading turns into swimming.
const WADE := 1.2
const UPRIGHT := Transform3D(Basis(), Vector3(0.0, 0.88, 0.0))

var companion_id: String = GameManager.active_companion
var target: Node3D = null
## True in scenes that are water from wall to wall.
var swim: bool = false

var _rig: ActorRig
var _walker: Walker
var _kit: DiveKit
var _following := false
var _repath := 0.0
var _lost := 0.0
var _afloat := false
var _dive := DiveMotion.new()
var _pose: DiverPose
var _bubbles: BreathBubbles
var _shape: CollisionShape3D
var _lie := 0.0
var _pitch := 0.0
var _turning := 0.0
var _swimming := false
var _talking := false

var _mount: Node3D = null
var _mount_hips := Vector3.ZERO
var _ride: RidePoseModifier = null


func _ready() -> void:
	add_to_group("companion_follower")
	collision_layer = 0
	collision_mask = 1
	_rig = ActorRig.spawn(self, GameManager.companion_model_path(), GameManager.companion_anims_path(), 1.76)
	if _rig == null:
		return
	_walker = Walker.new(self, _rig)
	_walker.acceleration = 9.0
	_kit = DiveKit.wear(_rig)
	_pose = DiverPose.new()
	_pose.influence = 0.0
	_rig.add_modifier(_pose)
	_bubbles = BreathBubbles.from(_rig.skeleton, target.water_level if target else 0.0)
	var body := CapsuleShape3D.new()
	body.height = 1.7
	body.radius = 0.3
	_shape = CollisionShape3D.new()
	_shape.shape = body
	_shape.transform = UPRIGHT
	add_child(_shape)
	_ride = RidePoseModifier.new()
	_ride.influence = 0.0
	_ride.lean_deg = 5.0
	_rig.add_modifier(_ride)
	if target:
		_rig.look_at_visitor(target, 5.0)
	Story.changed.connect(_offer_to_talk)
	_offer_to_talk()


## The buddy is always close by, so the prompt only shows when the story has
## something for the two to talk about.
func _offer_to_talk() -> void:
	if Story.needs("talk:buddy") and not is_in_group("interactable"):
		add_to_group("interactable")
	elif not Story.needs("talk:buddy") and is_in_group("interactable"):
		remove_from_group("interactable")


func get_prompt() -> String:
	return "Talk it over with %s" % GameManager.companion_name()


func interact(player: Node) -> void:
	_talking = true
	_walker.halt()
	player.face_toward(global_position)
	await Story.converse("buddy", GameManager.companion_name(), PackedStringArray())
	_talking = false


## Sit behind the rider: `hips` is where the hip joint goes in `mount` space.
func mount_to(mount: Node3D, hips: Vector3) -> void:
	_mount = mount
	_mount_hips = hips
	velocity = Vector3.ZERO
	_float(false)
	_stand_up()
	_rig.feet.standing = false
	_rig.play(RigMotion.SIT)
	_ride.influence = 1.0


func dismount() -> void:
	_mount = null
	_ride.influence = 0.0
	rotation = Vector3(0.0, rotation.y, 0.0)
	_rig.feet.standing = true
	_rig.play("ual1_Idle")


func is_riding() -> bool:
	return is_instance_valid(_mount)


func ride_pose() -> RidePoseModifier:
	return _ride


func _physics_process(delta: float) -> void:
	if _rig == null:
		return
	if is_instance_valid(_mount):
		var seat := _mount.global_transform * Transform3D(Basis(), _mount_hips - _rig.motion.seat_hips)
		global_transform = seat.orthonormalized()
		return
	if _talking and not _afloat:
		_walker.step(delta, 0.0)
		_walker.turn_toward(target.global_position, delta)
		_rig.play("ual1_Idle_Talking")
		return
	if not is_instance_valid(target) or not target.visible:
		if _afloat:
			_swim(delta, global_position)
		else:
			_rig.play("ual1_Idle")
		return
	_float(swim or _is_deep(global_position))
	if _afloat:
		var beside: Basis = target.facing()
		_swim(delta, target.global_position + beside.x * 1.7 + beside.z * 0.9)
	else:
		_walk(delta)
	if global_position.distance_to(target.global_position) > LOST_AT:
		_rejoin()


func _float(on: bool) -> void:
	if on == _afloat:
		return
	_afloat = on
	_kit.show_kit(on)
	_walker.halt()
	_rig.feet.standing = not on
	create_tween().tween_property(_pose, "influence", 1.0 if on else 0.0, 0.4)
	if on:
		_rig.play("ual1_Idle")
		_dive.start(velocity, rotation.y)
	else:
		_bubbles.breathe(false)
		create_tween().tween_method(_lie_down, _lie, 0.0, 0.5)
		_shape.transform = UPRIGHT


func _stand_up() -> void:
	_lie_down(0.0)
	_shape.transform = UPRIGHT


func _lie_down(share: float) -> void:
	_lie = share
	_pose.lying = share
	_pose.treading = 1.0 - share
	_rig.transform = SwimPose.lay(0.0, share, _pitch, _turning)


func _water_y() -> float:
	return target.water_level


func _is_deep(at: Vector3) -> bool:
	var world := get_parent()
	if not world.has_method("get_island_ground_y"):
		return false
	if GroundNav.is_open(at) and GroundNav.current and GroundNav.height_at(at) > -0.4 and at.y > -0.6:
		return false
	return _water_y() - float(world.call("get_island_ground_y", at)) > WADE


func _walk(delta: float) -> void:
	var gap := target.global_position - global_position
	gap.y = 0.0
	var distance := gap.length()
	_following = distance > (NEAR if _following else FAR)
	_repath -= delta
	if _following and _repath <= 0.0:
		_repath = 0.3
		if not _walker.go(target.global_position - gap.normalized() * NEAR * 0.7):
			_walker.follow([target.global_position])
	elif not _following:
		_walker.halt()
	var pace := Vector2(target.velocity.x, target.velocity.z).length()
	var before := global_position
	_walker.step(delta, clampf(pace + (distance - FAR) * 0.8, 1.3, 5.6))
	if not GroundNav.is_open(global_position) and get_parent().has_method("get_island_ground_y"):
		global_position.y = maxf(float(get_parent().call("get_island_ground_y", global_position)), global_position.y - 2.0 * delta)
	if not _walker.is_walking():
		_walker.turn_toward(target.global_position, delta * 0.4)
	_lost = _lost + delta if _following and before.distance_to(global_position) < 0.15 * delta else 0.0
	if _lost > LOST_AFTER:
		_rejoin()


func _swim(delta: float, spot: Vector3) -> void:
	var way := spot - global_position
	_swimming = way.length() > (0.8 if _swimming else 1.7)
	var water := Sea.current(global_position)
	var above := global_position.y - (_water_y() + Sea.height(global_position.x, global_position.z) - SwimPose.draft(_dive.pace(water)))
	var awash: bool = above > -0.45 and not swim and way.y > -0.9
	if awash:
		way.y = 0.0
	velocity = _dive.step(way.normalized() if _swimming else Vector3.ZERO, way.length() > 4.0, 0.0, water, delta)
	if awash:
		velocity = _dive.ride(above, delta)
	elif not _swimming:
		velocity.y += clampf(way.y, -1.0, 1.0) * 0.8 * delta
	move_and_slide()
	_dive.velocity = velocity

	var before := rotation.y
	if _swimming and Vector2(_dive.heading.x, _dive.heading.z).length() > 0.15:
		rotation.y = atan2(-_dive.heading.x, -_dive.heading.z)
	elif not _swimming:
		_walker.turn_to(target.facing().get_euler().y, delta * 0.4)
		_dive.heading = WalkMotion.heading(rotation.y)
	var ease_in := 1.0 - exp(-4.0 * delta)
	_turning = lerpf(_turning, clampf(angle_difference(before, rotation.y) / delta * 0.4, -1.0, 1.0), ease_in)
	_pitch = lerpf(_pitch, asin(clampf(_dive.heading.y, -1.0, 1.0)), ease_in)
	_pose.phase = _dive.phase
	_pose.effort = _dive.effort
	_pose.breath = _dive.breath
	_pose.turning = _turning
	_lie_down(move_toward(_lie, 0.0 if awash and _dive.pace(water) < 0.7 else 1.0, 1.7 * delta))
	_shape.transform = _rig.transform * UPRIGHT
	_bubbles.breathe(_dive.exhaling and not awash)


## Left behind, for instance across a wall: step back in out of the camera's
## sight rather than pop up in front of it.
func _rejoin() -> void:
	_lost = 0.0
	var camera := get_viewport().get_camera_3d()
	for _attempt in 10:
		var spot := GroundNav.stroll_point(target.global_position, 4.5)
		if spot.is_finite() and camera and camera.is_position_in_frustum(spot + Vector3.UP):
			continue
		if spot.is_finite():
			global_position = Vector3(spot.x, GroundNav.height_at(spot), spot.z)
			return
	global_position = target.global_position + target.facing().z * 1.6
