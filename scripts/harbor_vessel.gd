extends Node3D

## A moored boat needs a smaller, slower motion than the player vessel. Keeping
## this on the vessel root means every procedural hull below it stays aligned
## with its ropes, mast, and deck equipment.

@export var bob_height: float = 0.055
@export var bob_speed: float = 1.15
@export var roll_degrees: float = 1.3

var _base_y := 0.0
var _phase := 0.0


func _ready() -> void:
	_base_y = position.y
	_phase = float(get_instance_id() % 97) * 0.17


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 + _phase
	position.y = _base_y + sin(t * bob_speed) * bob_height
	rotation.z = deg_to_rad(sin(t * bob_speed * 0.72) * roll_degrees)
	rotation.x = deg_to_rad(cos(t * bob_speed * 0.51) * roll_degrees * 0.48)
