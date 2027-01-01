class_name StorySpot
extends Node3D

## An object the story wants Khem to look at, pick up or act on. It exists only
## while a step needs it. StoryTable.SPOTS says what it is and what is said.

signal used(slot: String)

const GLINT := Color(1.0, 0.86, 0.45)

var slot := ""
var spot := {}

var _glint: MeshInstance3D
var _light: OmniLight3D
var _busy := false


static func create(slot_name: String, table: Dictionary) -> StorySpot:
	var made := StorySpot.new()
	made.slot = slot_name
	made.spot = table
	made.name = "Spot_" + slot_name.replace("#", "_")
	return made


func _ready() -> void:
	add_to_group("interactable")
	var path: String = spot.get("model", "")
	if ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		add_child(model)
		ModelUtils.scale_to_height(model, spot.get("height", 0.4))
		ModelUtils.ground_model(model, global_position.y)
	_glint = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	_glint.mesh = quad
	_glint.material_override = _glint_material()
	_glint.position.y = float(spot.get("height", 0.4)) + 0.22
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glint)
	_light = OmniLight3D.new()
	_light.light_color = GLINT
	_light.light_energy = 0.5
	_light.omni_range = 1.8
	_light.position.y = _glint.position.y
	add_child(_light)


func _process(_delta: float) -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0032)
	_glint.scale = Vector3.ONE * lerpf(0.75, 1.1, beat)
	_light.light_energy = lerpf(0.25, 0.7, beat)


func get_prompt() -> String:
	return spot["prompt"]


func interact(player: Node) -> void:
	if _busy:
		return
	_busy = true
	if player.has_method("face_toward"):
		player.face_toward(global_position)
	if spot.has("lines"):
		await Story.play(spot["lines"], spot.get("ask", {}))
	else:
		AudioManager.play_sfx_path(GameManager.SFX_CLICK, -8.0)
	used.emit(slot)
	Story.find(slot)


func _glint_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/glint.gdshader")
	material.set_shader_parameter("tint", GLINT)
	return material
