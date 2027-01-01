extends Node3D

## A leafy roadside forest that frames the town. Trees are scattered in belts
## that sit BEYOND the play-area walls (the player can't reach them), so they
## give a lush, cozy island horizon with no collision cost. Uses the bundled
## MultiMesh impostor-LOD forest (web-safe).

const LEAF_SHADER: Shader = preload("res://assets/trees/leaf_atlas.gdshader")
const LEAF_ATLAS: Texture2D = preload("res://assets/trees/foliage/deciduous_green.png")
const BARK_TEXTURE: Texture2D = preload("res://assets/trees/bark/oak_bark.png")

const ATLAS_CELLS := 2
const BARK_COLOR := Color(0.38, 0.27, 0.18)
const TREE_PARAMS := {
	"trunk_height": 9.0,
	"trunk_radius": 0.26,
	"taper": 0.5,
	"levels": 3.0,
	"branches_per_level": 4.0,
	"branch_angle_deg": 48.0,
	"length_ratio": 0.62,
	"radius_ratio": 0.6,
	"gnarl": 0.45,
	"upward_bias": 0.25,
	"branch_start": 0.35,
	"branch_mode": 0.0,
	"length_falloff": 0.15,
	"droop": 0.0,
	"cluster_along": 0.15,
	"cluster_flatten": 0.0,
	"leaf_card_size": 2.0,
	"leaves_per_cluster": 8.0,
	"cluster_radius": 1.4,
	"leaf_size_jitter": 0.35,
}
const SHADER_OVERRIDES := {
	"billboard_strength": 1.0,
	"bottom_darken": 0.0,
}
const VARIANT_JITTER := {
	"trunk_height": 0.2,
	"trunk_radius": 0.15,
	"taper": 0.1,
	"branch_angle_deg": 0.15,
	"length_ratio": 0.08,
	"radius_ratio": 0.08,
	"gnarl": 0.3,
	"upward_bias": 0.25,
	"droop": 0.2,
	"leaf_card_size": 0.12,
	"cluster_radius": 0.15,
}


func _ready() -> void:
	# Belts hug the inland edges of the town, all beyond the boundary walls.
	_spawn_belt(Vector3(0, 0, -112), 55, 42.0)
	_spawn_belt(Vector3(-104, 0, -32), 40, 30.0)
	_spawn_belt(Vector3(104, 0, -32), 40, 30.0)
	_spawn_belt(Vector3(-50, 0, -100), 30, 26.0)
	_spawn_belt(Vector3(55, 0, -100), 30, 26.0)


func _make_materials() -> Array:
	var leaf_mat := TreeForest.make_leaf_material(LEAF_SHADER, LEAF_ATLAS, SHADER_OVERRIDES)
	var bark_mat := TreeForest.make_bark_material(BARK_COLOR, BARK_TEXTURE)
	return [leaf_mat, bark_mat]


func _spawn_belt(center: Vector3, count: int, radius: float) -> void:
	var anchor := Node3D.new()
	anchor.position = center
	add_child(anchor)
	var mats := _make_materials()
	var forest := TreeForest.new()
	forest.setup(TREE_PARAMS, ATLAS_CELLS, mats[0], mats[1], count, radius, {
		"variant_jitter": VARIANT_JITTER,
		"cast_leaf_shadows": false,
	})
	anchor.add_child(forest)
	forest.build()
