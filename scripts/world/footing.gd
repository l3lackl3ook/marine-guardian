class_name Footing

## What is underfoot, and what that does to a walker.

enum Kind { STONE, GRASS, SAND, WET_SAND, WOOD }

## Share of his usual speed a walker keeps.
const PACE := {Kind.SAND: 0.80, Kind.WET_SAND: 0.90}
const SOUND := {
	Kind.STONE: "step_stone", Kind.GRASS: "step_grass", Kind.SAND: "step_sand",
	Kind.WET_SAND: "step_wet_sand", Kind.WOOD: "step_wood",
}
## A floor or a deck says what it is made of under this name. Anything without
## it is hard, and open ground answers `ASK`, since it changes from place to place.
const TAG := &"footing"
const ASK := -1
## Water up to the hips leaves this much of his speed.
const DEEPEST_WADE := 1.15
const SLOWEST_WADE := 0.40


static func kind(floor_body: Object, world: Node, at: Vector3) -> Kind:
	var what: int = floor_body.get_meta(TAG, Kind.STONE) if is_instance_valid(floor_body) else ASK
	if what != ASK:
		return what as Kind
	return world.footing_at(at) if world.has_method("footing_at") else Kind.STONE


static func pace(what: Kind, water_depth: float) -> float:
	var wading := lerpf(1.0, SLOWEST_WADE, smoothstep(0.06, DEEPEST_WADE, water_depth))
	return float(PACE.get(what, 1.0)) * wading


static func sound(clip: String, takes := 4) -> String:
	return "res://assets/audio/sfx/movement/%s_%d.wav" % [clip, randi_range(1, takes)]
