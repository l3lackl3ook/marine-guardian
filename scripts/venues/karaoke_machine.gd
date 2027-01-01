extends Node3D

## The VIP karaoke machine. Press E to make Khem sing — triggers an upbeat
## karaoke track and pulses the colourful stage lights. Press E again to stop.

var lights: Array = []     # OmniLight3D nodes to pulse while singing
var _active: bool = false
var _t: float = 0.0
var _base_energy: Array = []


func _ready() -> void:
	add_to_group("interactable")
	for l in lights:
		var ol := l as OmniLight3D
		_base_energy.append(ol.light_energy if ol else 3.0)


func get_prompt() -> String:
	return "Stop singing" if _active else "Sing karaoke"


func interact(player: Node) -> void:
	if _active:
		_stop(player)
	else:
		_start(player)


func _start(player: Node) -> void:
	_active = true
	if player and player.has_method("start_performance"):
		player.start_performance("ual1_Celebration")
	if ResourceLoader.exists(GameManager.MUSIC_KARAOKE):
		AudioManager.play_music_path(GameManager.MUSIC_KARAOKE, -4.0, 0.4)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast("Singing on the VIP stage!", Color(1.0, 0.7, 0.95))


func _stop(player: Node) -> void:
	_active = false
	if player and player.has_method("stop_performance"):
		player.stop_performance()
	if ResourceLoader.exists(GameManager.MUSIC_CLUB):
		AudioManager.play_music_path(GameManager.MUSIC_CLUB, -7.0, 0.6)


func _process(delta: float) -> void:
	if not _active or lights.is_empty():
		return
	_t += delta
	for i in lights.size():
		var ol := lights[i] as OmniLight3D
		if ol:
			var base: float = _base_energy[i] if i < _base_energy.size() else 3.0
			ol.light_energy = base + 2.8 * absf(sin(_t * 3.4 + float(i) * 1.3))
			ol.light_color = Color.from_hsv(fmod(_t * 0.25 + float(i) * 0.2, 1.0), 0.8, 1.0)
