extends Area3D

## When Khem steps into a venue, swap to its music/ambience; when he leaves,
## return to the gentle exploration theme + ocean waves.

@export var music_path: String = ""
@export var ambient_path: String = ""
@export var music_db: float = -6.0
@export var ambient_db: float = -12.0
var box_size: Vector3 = Vector3(14, 6, 12)

var _inside: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2   # detect the player body (collision layer 2)
	monitoring = true
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	col.shape = bs
	col.position.y = box_size.y * 0.5
	add_child(col)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body: Node) -> void:
	if not body.is_in_group("player") or _inside:
		return
	_inside = true
	if music_path != "" and ResourceLoader.exists(music_path):
		AudioManager.play_music_path(music_path, music_db, 0.8)
	if ambient_path != "" and ResourceLoader.exists(ambient_path):
		AudioManager.play_ambient_path(ambient_path, ambient_db)


func _on_exit(body: Node) -> void:
	if not body.is_in_group("player") or not _inside:
		return
	_inside = false
	AudioManager.play_music_path(GameManager.MUSIC_EXPLORE, -9.0, 1.2)
	AudioManager.play_ambient_path(GameManager.AMB_OCEAN, -14.0)
