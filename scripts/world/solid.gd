class_name Solid

## Collision that follows what is seen. Models sculpted for this game bring
## their own simple hulls along as nodes named `solid...`. Every other model has
## a set of hulls baked beside it. Leaves and grass bring none and give way.

const FOLDER := "res://assets/colliders/%s.res"


## Gives `body` the shape of `model`, which is somewhere below it or shares its
## place. Returns how many pieces it took.
static func follow(model: Node3D, body: CollisionObject3D) -> int:
	var into := body.global_transform.affine_inverse()
	var own := model.find_children("solid*", "MeshInstance3D", true, false)
	for part: MeshInstance3D in own:
		_add(body, into * part.global_transform * part.mesh.get_faces())
		part.queue_free()
	if not own.is_empty():
		return own.size()
	var path := FOLDER % model.scene_file_path.get_file().get_basename()
	if not ResourceLoader.exists(path):
		push_error("No collision hulls for %s. Run tools/colliders/bake.gd." % model.scene_file_path)
		return 0
	var baked := load(path) as HullSet
	for points in baked.hulls:
		_add(body, into * model.global_transform * points)
	return baked.hulls.size()


## The same for something that never moves: a body of its own beside the model.
static func stand(model: Node3D, layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = layer
	body.collision_mask = 0
	model.get_parent().add_child(body)
	body.global_transform = Transform3D(Basis(), model.global_position)
	follow(model, body)
	return body


## An upright round post, such as a trunk whose crown lets everybody pass.
static func post(parent: Node3D, at: Vector3, radius: float, height: float, layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = radius
	drum.height = height
	shape.shape = drum
	shape.position.y = height * 0.5
	body.add_child(shape)
	parent.add_child(body)
	body.position = at
	return body


static func _add(body: CollisionObject3D, points: PackedVector3Array) -> void:
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	body.add_child(shape)
