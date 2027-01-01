class_name StoryStage
extends Node3D

## Sets the current step up inside a world: the things to find, the thing to
## photograph, and a small gold mark over whatever comes next. The world tells
## it where places are; the table tells it what belongs there.

const PEOPLE_AT_THE_LAB := ["sorn", "sun", "wut", "taro"]

var scene_key := ""
var world: Node3D
## Name of a place -> where it is, in world space.
var places := {}

var _spots := {}
var _marks: Array[Node3D] = []
var _lantern: WaitSpot


## Call once the world and its player exist. The world must have a method
## story_places() returning {name: Vector3}.
static func open(in_world: Node3D, key: String) -> StoryStage:
	var stage := StoryStage.new()
	stage.name = "StoryStage"
	stage.scene_key = key
	stage.world = in_world
	stage.places = in_world.story_places()
	in_world.add_child(stage)
	return stage


func _ready() -> void:
	Story.changed.connect(_refresh)
	GameManager.companion_changed.connect(func(_id: String) -> void: _refresh())
	_refresh()
	Story.report.call_deferred("enter:" + scene_key)


func _refresh() -> void:
	for id: String in StoryTable.SPOTS:
		var spot: Dictionary = StoryTable.SPOTS[id]
		if spot["scene"] != scene_key:
			continue
		var wanted := Story.needs("find:" + id)
		for i in spot["at"].size():
			var slot := "%s#%d" % [id, i]
			var here := wanted and not Story.found.has(slot)
			if here and not _spots.has(slot):
				_place(slot, spot, spot["at"][i])
			elif not here and _spots.has(slot):
				_spots[slot].queue_free()
				_spots.erase(slot)
	_offer_to_wait()
	_mark_targets()


func _offer_to_wait() -> void:
	var wanted := scene_key == "hub" and Story.needs("night")
	if wanted and _lantern == null:
		_lantern = WaitSpot.new()
		_lantern.position = places["lantern"]
		add_child(_lantern)
	elif not wanted and _lantern:
		_lantern.queue_free()
		_lantern = null


func _place(slot: String, spot: Dictionary, place: String) -> void:
	var made := StorySpot.create(slot, spot)
	made.used.connect(_on_used)
	var moving: Node3D = world.story_ground(place) if world.has_method("story_ground") else null
	var ground := moving if moving else self as Node3D
	made.position = ground.to_local(places[place])
	ground.add_child(made)
	_spots[slot] = made


## Worlds may show what an action did, e.g. the net coming loose.
func _on_used(slot: String) -> void:
	if world.has_method("on_story_spot"):
		world.on_story_spot(slot)


func _process(_delta: float) -> void:
	if not Story.needs("night"):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if scene_key == "hub" and player and GameManager.is_night() and world.on_the_pier(player.global_position):
		Story.report("night")


# --- The gold mark -------------------------------------------------------

func _mark_targets() -> void:
	for mark in _marks:
		mark.queue_free()
	_marks.clear()
	for event in Story.unmet():
		for target: Variant in _targets(event):
			var mark := StoryMark.new()
			add_child(mark)
			if target is Node3D:
				mark.follow(target)
			else:
				mark.global_position = target
			_marks.append(mark)


## Where an event can happen in this scene, or the way out if it is elsewhere.
func _targets(event: String) -> Array:
	var what := event.get_slice(":", 1)
	match event.get_slice(":", 0):
		"talk":
			var where := "interior" if what in PEOPLE_AT_THE_LAB else "hub"
			if what == "buddy":
				return get_tree().get_nodes_in_group("companion_follower")
			return _people([what]) if scene_key == where else _way_to(where)
		"buddy":
			return _people(["sun", "wut", "taro"]) if scene_key == "interior" else _way_to("interior")
		"find":
			if StoryTable.SPOTS[what]["scene"] != scene_key:
				return _way_to(StoryTable.SPOTS[what]["scene"])
			var here := []
			for slot: String in _spots:
				if slot.begins_with(what + "#"):
					here.append(_spots[slot])
			return here
		"photo":
			if StoryTable.SUBJECTS.has(what):
				var where: String = StoryTable.SUBJECTS[what]["scene"]
				return [places[what]] if scene_key == where else _way_to(where)
			return _way_to("hub")
		"board":
			return [places["jetski"]] if scene_key == "hub" else _way_to("hub")
		"dive":
			return [places["buoy"]] if scene_key == "hub" else _way_to("hub")
		"night":
			return [places["lantern"] + Vector3.UP * 0.9] if scene_key == "hub" else _way_to("hub")
		"enter":
			return _way_to(what)
	return []


func _people(ids: Array) -> Array:
	var found := []
	for person in get_tree().get_nodes_in_group("npc"):
		if str(person.get("npc_id")) in ids or str(person.get("companion_id")) in ids:
			found.append(person)
	return found


func _way_to(scene: String) -> Array:
	var way := "to_" + scene
	return [places[way]] if places.has(way) else []
