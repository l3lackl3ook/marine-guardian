extends Node

## Global audio: music, looping ambience, and a pooled SFX bank.
## Handles the web autoplay block (queues music until first user gesture)
## and forces STREAM playback so bus volume works on web (Godot 4.3+).

const MAX_SFX: int = 10

var music_player: AudioStreamPlayer
var ambient_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []

var _unlocked: bool = false
var _pending_music: AudioStream = null
var _pending_music_vol: float = -6.0
var _pending_ambient: AudioStream = null
var _pending_ambient_vol: float = -12.0

# Cache loaded streams so repeated play_sfx_path calls don't reload.
var _stream_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("web"):
		_unlocked = true
	_setup_buses()
	_create_players()


func _input(event: InputEvent) -> void:
	if _unlocked:
		return
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
		_unlocked = true
		if _pending_music:
			_play_music_now(_pending_music, _pending_music_vol, 1.0)
			_pending_music = null
		if _pending_ambient:
			_play_ambient_now(_pending_ambient, _pending_ambient_vol)
			_pending_ambient = null


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _create_players() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	music_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(music_player)

	ambient_player = AudioStreamPlayer.new()
	ambient_player.bus = "SFX"
	ambient_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(ambient_player)

	for i in MAX_SFX:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(p)
		sfx_players.append(p)


func _load_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _stream_cache.has(path):
		return _stream_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var s := load(path) as AudioStream
	if s:
		# Loop long music/ambient streams.
		if s is AudioStreamMP3:
			pass
		_stream_cache[path] = s
	return s


# ---- Music --------------------------------------------------------------

func play_music(stream: AudioStream, volume_db: float = -6.0, fade_in: float = 1.0) -> void:
	if stream == null:
		return
	if not _unlocked:
		_pending_music = stream
		_pending_music_vol = volume_db
		return
	_play_music_now(stream, volume_db, fade_in)


func play_music_path(path: String, volume_db: float = -6.0, fade_in: float = 1.0) -> void:
	var s := _load_stream(path)
	if s and s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	play_music(s, volume_db, fade_in)


func _play_music_now(stream: AudioStream, volume_db: float, fade_in: float = 1.0) -> void:
	if music_player.stream == stream and music_player.playing:
		return
	music_player.stream = stream
	if fade_in > 0.0:
		music_player.volume_db = -40.0
		music_player.play()
		create_tween().tween_property(music_player, "volume_db", volume_db, fade_in)
	else:
		music_player.volume_db = volume_db
		music_player.play()


func stop_music(fade_out: float = 0.5) -> void:
	if fade_out > 0.0 and music_player.playing:
		var tw := create_tween()
		tw.tween_property(music_player, "volume_db", -40.0, fade_out)
		tw.tween_callback(music_player.stop)
	else:
		music_player.stop()


# ---- Ambient ------------------------------------------------------------

func play_ambient_path(path: String, volume_db: float = -12.0) -> void:
	var s := _load_stream(path)
	if s and s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	if s == null:
		return
	if not _unlocked:
		_pending_ambient = s
		_pending_ambient_vol = volume_db
		return
	_play_ambient_now(s, volume_db)


func _play_ambient_now(stream: AudioStream, volume_db: float) -> void:
	if ambient_player.stream == stream and ambient_player.playing:
		return
	ambient_player.stream = stream
	ambient_player.volume_db = volume_db
	ambient_player.play()


func stop_ambient() -> void:
	ambient_player.stop()


# ---- SFX ----------------------------------------------------------------

func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	if stream == null:
		return
	for p in sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.pitch_scale = 1.0 if pitch_variation <= 0.0 else randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
			p.play()
			return


func play_sfx_path(path: String, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	play_sfx(_load_stream(path), volume_db, pitch_variation)
