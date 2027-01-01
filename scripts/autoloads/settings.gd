extends Node

## The player's own preferences, kept between games in user://settings.cfg.

signal changed()

const PATH := "user://settings.cfg"
const BUSES := {"master": "Master", "music": "Music", "effects": "SFX"}

var volume := {"master": 1.0, "music": 0.8, "effects": 1.0}
## 1.0 is the speed the game was tuned for.
var mouse := 1.0
var invert_y := false
var reduced_motion := false


func _ready() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		for key: String in volume:
			volume[key] = clampf(file.get_value("volume", key, volume[key]), 0.0, 1.0)
		mouse = clampf(file.get_value("controls", "mouse", mouse), 0.2, 3.0)
		invert_y = file.get_value("controls", "invert_y", invert_y)
		reduced_motion = file.get_value("display", "reduced_motion", reduced_motion)
	_apply()


func set_volume(key: String, value: float) -> void:
	volume[key] = value
	_store()


func set_option(key: String, value: Variant) -> void:
	set(key, value)
	_store()


func _store() -> void:
	_apply()
	var file := ConfigFile.new()
	for key: String in volume:
		file.set_value("volume", key, volume[key])
	file.set_value("controls", "mouse", mouse)
	file.set_value("controls", "invert_y", invert_y)
	file.set_value("display", "reduced_motion", reduced_motion)
	file.save(PATH)
	changed.emit()


func _apply() -> void:
	for key: String in volume:
		var bus := AudioServer.get_bus_index(BUSES[key])
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume[key], 0.0001)))
			AudioServer.set_bus_mute(bus, volume[key] <= 0.001)
