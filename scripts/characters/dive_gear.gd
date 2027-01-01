class_name DiveGear

## The parts of Khem's suit that come on and off. In the water he wears mask,
## regulator and fins. On land they are put away and the regulator hangs from
## its clip on the vest.

const IN_WATER: Array[String] = ["mask", "lens", "regulator", "fins"]
const ON_LAND: Array[String] = ["regulator_down"]


static func wear(model: Node, wet: bool) -> void:
	for part in IN_WATER:
		_show(model, part, wet)
	for part in ON_LAND:
		_show(model, part, not wet)


static func _show(model: Node, part: String, on: bool) -> void:
	var found := model.find_child(part, true, false) as Node3D
	if found == null:
		push_error("The diving suit has no part named %s." % part)
		return
	found.visible = on
