extends Node3D

## A swinging shop door. The node itself is the HINGE (placed at the door-frame
## edge); the panel hangs off it. Press E to open/close — the whole venue is
## still one seamless scene, but you genuinely walk in through a door.

@export var door_width: float = 2.2
@export var door_height: float = 2.5
@export var panel_color: Color = Color(0.4, 0.28, 0.18)

var _open: bool = false
var _tw: Tween


func _ready() -> void:
	add_to_group("interactable")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)

	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(door_width, door_height, 0.09)
	panel.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = panel_color
	mat.roughness = 0.8
	panel.material_override = mat
	panel.position = Vector3(door_width * 0.5, door_height * 0.5, 0)
	body.add_child(panel)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	col.shape = bs
	col.position = panel.position
	body.add_child(col)

	# A little porthole window + handle so it reads as a real shop door.
	var win := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(door_width * 0.4, 0.5, 0.1)
	win.mesh = wm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.6, 0.82, 0.9, 0.5)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.1
	win.material_override = wmat
	win.position = Vector3(door_width * 0.5, door_height * 0.68, 0)
	body.add_child(win)

	var knob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	knob.mesh = sm
	var kmat := StandardMaterial3D.new()
	kmat.albedo_color = Color(0.85, 0.75, 0.4)
	kmat.metallic = 0.7
	kmat.roughness = 0.3
	knob.material_override = kmat
	knob.position = Vector3(door_width * 0.88, door_height * 0.45, 0.08)
	body.add_child(knob)


func get_prompt() -> String:
	return "Close the door" if _open else "Open the door"


func interact(_player: Node) -> void:
	_open = not _open
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "rotation:y", -1.9 if _open else 0.0, 0.45)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	AudioManager.play_sfx_path(GameManager.SFX_CLICK, -8.0)
