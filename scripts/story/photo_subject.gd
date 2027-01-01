class_name PhotoSubject
extends Node3D

## Something other than an animal that the story wants a picture of. It answers
## the same calls as a fish, so the camera treats both alike.

var id := ""


static func create(subject: String) -> PhotoSubject:
	var made := PhotoSubject.new()
	made.id = subject
	made.name = "Subject_" + subject
	return made


func _ready() -> void:
	Story.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var wanted := Story.needs("photo:" + id)
	if wanted and not is_in_group("photo_subject"):
		add_to_group("photo_subject")
	elif not wanted and is_in_group("photo_subject"):
		remove_from_group("photo_subject")


func get_species_id() -> String:
	return id


## Gives the player a moment with the picture before anybody comments on it.
func on_photographed() -> void:
	var after: Array = Story.current().get("after", [])
	Story.report("photo:" + id)
	await get_tree().create_timer(1.6).timeout
	var player := get_tree().get_first_node_in_group("player")
	player.put_phone_away()
	await Story.play(after)
