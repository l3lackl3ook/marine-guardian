class_name RigMotion
extends RefCounted

## What a rig's own clips do, measured in metres from its skeleton. Movers ask
## this for the clip that fits a ground speed, and seats ask it where the hips
## land, so neither carries hand-tuned numbers that go wrong on the next rig.

const WALK := "ual1_Walk"
const BRISK := "gait/brisk"
const JOG := "ual1_Jog_Fwd"
const SIT := "ual1_Sitting_Idle"
const SHARED_JOG := "res://assets/characters/khem/khem_animations.tres"
const SHARED_SIT := "res://assets/characters/khem_hd/khem_hd_animations.tres"

## Share of the cycle in which the left foot is flat and carries the body.
const STANCE := {WALK: Vector2(0.15, 0.45), BRISK: Vector2(0.08, 0.26), JOG: Vector2(0.05, 0.14)}
## Share of the jog mixed into the walk to get a stride for 1.5 to 3.4 m/s.
const BRISK_MIX := 0.27
const BRISK_KEYS := 24
const BRISK_FROM := 1.45
const JOG_FROM := 3.4
const STILL := 0.06

## The stock standing clips are a fencer's guard: one foot half a metre ahead of
## the other, the back one turned out. This much of that is kept.
const STANDING: Array[String] = ["ual1_Idle", "ual1_Idle_Talking", "ual1_Idle_LookAround", "ual1_Drink"]
const GUARD_KEPT := 0.24
const FIST_KEPT := 0.55
const CALM_KEYS := 32
const LEG: Array[String] = ["UpperLeg", "LowerLeg", "Foot", "Toes"]
const FINGERS: Array[String] = ["Thumb", "Index", "Middle", "Ring", "Little"]

static var _measured := {}

var metres_per_second := {}
var seat_hips := Vector3.ZERO

var _player: AnimationPlayer
var _skeleton: Skeleton3D


## `space` is the node whose -Z is the way this person faces.
static func of(player: AnimationPlayer, skeleton: Skeleton3D, space: Node3D, key: String) -> RigMotion:
	var motion := RigMotion.new()
	motion._player = player
	motion._skeleton = skeleton
	motion._lend(SIT, SHARED_SIT)
	motion._add_gaits(key)
	motion._stand_at_ease(key)
	if not _measured.has(key):
		_measured[key] = motion._measure(space)
	motion.metres_per_second = _measured[key]["speeds"]
	motion.seat_hips = _measured[key]["seat_hips"]
	return motion


func clip_for(speed: float) -> String:
	var wanted := WALK if speed < BRISK_FROM else (BRISK if speed < JOG_FROM else JOG)
	return wanted if metres_per_second.has(wanted) else WALK


## Playback rate at which the planted foot stays where it is on the ground.
func rate_for(clip: String, speed: float) -> float:
	return speed / maxf(float(metres_per_second.get(clip, 1.0)), 0.01)


## Clips that only some of the cast were given, lent to the rest.
func _lend(clip: String, from: String) -> void:
	if _player.has_animation(clip) or not ResourceLoader.exists(from):
		return
	var copy := (load(from) as AnimationLibrary).get_animation(clip).duplicate() as Animation
	copy.loop_mode = Animation.LOOP_LINEAR
	_player.get_animation_library("").add_animation(clip, copy)


func _add_gaits(key: String) -> void:
	if not _player.has_animation(WALK):
		return
	var jog: Animation = null
	if _player.has_animation(JOG):
		jog = _player.get_animation(JOG)
	elif ResourceLoader.exists(SHARED_JOG):
		jog = (load(SHARED_JOG) as AnimationLibrary).get_animation(JOG)
		jog.loop_mode = Animation.LOOP_LINEAR
		_player.get_animation_library("").add_animation(JOG, jog)
	if jog == null or _player.has_animation_library("gait"):
		return
	if not _measured.has("gait:" + key):
		var library := AnimationLibrary.new()
		library.add_animation("brisk", _mix(_player.get_animation(WALK), jog, BRISK_MIX))
		_measured["gait:" + key] = library
	_player.add_animation_library("gait", _measured["gait:" + key])


func _stand_at_ease(key: String) -> void:
	var library := _player.get_animation_library("")
	for clip in STANDING:
		if not library.has_animation(clip):
			continue
		var made := "ease:%s:%s" % [key, clip]
		if not _measured.has(made):
			_measured[made] = _at_ease(library.get_animation(clip))
		library.remove_animation(clip)
		library.add_animation(clip, _measured[made])


## Draws the legs in under an unchanged upper body, and sets the hips to the
## height at which both soles still touch the floor.
func _at_ease(guard: Animation) -> Animation:
	var calm := guard.duplicate() as Animation
	var turns := {}
	var places := {}
	for track in guard.get_track_count():
		var bone := str(guard.track_get_path(track).get_concatenated_subnames())
		if _skeleton.find_bone(bone) < 0:
			continue
		if guard.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			turns[bone] = track
		elif guard.track_get_type(track) == Animation.TYPE_POSITION_3D:
			places[bone] = track
	if not (turns.has("Hips") and places.has("Hips")):
		push_error("A standing clip without hips cannot be put at ease.")
		return calm
	var bent := turns.has("Spine")
	if not bent:
		turns["Spine"] = calm.add_track(Animation.TYPE_ROTATION_3D)
		calm.track_set_path(turns["Spine"], str(guard.track_get_path(turns["Hips"])).replace(":Hips", ":Spine"))
	var changed: Array[String] = ["Hips", "Spine"]
	for bone: String in turns:
		if LEG.any(func(part: String) -> bool: return bone.ends_with(part)) or FINGERS.any(func(part: String) -> bool: return part in bone):
			changed.append(bone)
	for bone in changed:
		_clear_keys(calm, turns[bone])
	var back := _rest_turn("Spine")
	_clear_keys(calm, places["Hips"])
	for i in CALM_KEYS + 1:
		var at := guard.length * i / CALM_KEYS
		var pose := {}
		for bone in changed:
			var kept := FIST_KEPT if FINGERS.any(func(part: String) -> bool: return part in bone) else GUARD_KEPT
			if bone != "Spine":
				pose[bone] = _rest_turn(bone).slerp(guard.rotation_track_interpolate(turns[bone], at), kept)
		if bent:
			back = guard.rotation_track_interpolate(turns["Spine"], at)
		pose["Spine"] = (pose["Hips"] as Quaternion).inverse() * guard.rotation_track_interpolate(turns["Hips"], at) * back
		for bone in changed:
			calm.rotation_track_insert_key(turns[bone], at, pose[bone])
		var hips := guard.position_track_interpolate(places["Hips"], at)
		hips.y -= minf(_sole_height("Left", hips, pose), _sole_height("Right", hips, pose)) / _skeleton.motion_scale
		calm.position_track_insert_key(places["Hips"], at, hips)
	return calm


static func _clear_keys(clip: Animation, track: int) -> void:
	for key in range(clip.track_get_key_count(track) - 1, -1, -1):
		clip.track_remove_key(track, key)


func _rest_turn(bone: String) -> Quaternion:
	return _skeleton.get_bone_rest(_skeleton.find_bone(bone)).basis.get_rotation_quaternion()


## How far a pose holds a sole above the floor that it stands on at rest. The
## player multiplies hip keys by the motion scale of the skeleton.
func _sole_height(side: String, hips: Vector3, pose: Dictionary) -> float:
	var at := Transform3D(Basis(pose["Hips"] as Quaternion), hips * _skeleton.motion_scale)
	var lowest := INF
	for part in LEG:
		var bone := _skeleton.find_bone(side + part)
		if bone < 0:
			continue
		at *= Transform3D(Basis(pose.get(side + part, _rest_turn(side + part)) as Quaternion), _skeleton.get_bone_rest(bone).origin)
		if part == "Foot" or part == "Toes":
			lowest = minf(lowest, at.origin.y - _skeleton.get_bone_global_rest(bone).origin.y)
	return lowest


## Both cycles start on the same foot, so equal phases can be blended directly.
static func _mix(walk: Animation, jog: Animation, share: float) -> Animation:
	var out := Animation.new()
	out.length = lerpf(walk.length, jog.length, 0.5)
	out.loop_mode = Animation.LOOP_LINEAR
	for track in walk.get_track_count():
		var type := walk.track_get_type(track)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D:
			continue
		var path := walk.track_get_path(track)
		var other := jog.find_track(path, type)
		var made := out.add_track(type)
		out.track_set_path(made, path)
		for i in BRISK_KEYS + 1:
			var phase := float(i) / BRISK_KEYS
			var at := phase * out.length
			if type == Animation.TYPE_ROTATION_3D:
				var turn := walk.rotation_track_interpolate(track, phase * walk.length)
				if other >= 0:
					turn = turn.slerp(jog.rotation_track_interpolate(other, phase * jog.length), share)
				out.rotation_track_insert_key(made, at, turn)
			else:
				var place := walk.position_track_interpolate(track, phase * walk.length)
				if other >= 0:
					place = place.lerp(jog.position_track_interpolate(other, phase * jog.length), share)
				out.position_track_insert_key(made, at, place)
	return out


func _measure(space: Node3D) -> Dictionary:
	var speeds := {}
	for clip: String in STANCE:
		if not _player.has_animation(clip):
			continue
		var window: Vector2 = STANCE[clip]
		var from := _bone_in(clip, window.x, "LeftToes", space)
		var to := _bone_in(clip, window.y, "LeftToes", space)
		speeds[clip] = absf(to.z - from.z) / ((window.y - window.x) * _player.get_animation(clip).length)
	var hips := Vector3.ZERO
	if _player.has_animation(SIT):
		hips = _bone_in(SIT, 0.1, "Hips", space)
	return {"speeds": speeds, "seat_hips": hips}


func _bone_in(clip: String, phase: float, bone: String, space: Node3D) -> Vector3:
	_player.play(clip)
	_player.seek(_player.get_animation(clip).length * phase, true)
	_player.advance(0.0)
	var pose := _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))
	return space.global_transform.affine_inverse() * (_skeleton.global_transform * pose.origin)
