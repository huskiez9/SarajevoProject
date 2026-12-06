extends RefCounted

const DATA := preload("res://city/civic/cemetery_fences.json")
const Art := preload("res://city/art.gd")


static func build(parent: Node3D, site_name: String, historic: bool) -> void:
	var fence := Node3D.new()
	fence.name = "PerimeterFence"
	parent.add_child(fence)
	var stone: Array[Transform3D] = []
	var iron: Array[Transform3D] = []
	var faces := PackedVector3Array()
	var wall_height := .83 if historic else .34
	var total_height := wall_height if historic else 1.29
	for run: Array in DATA.data.get(site_name, []):
		var posts := PackedVector3Array()
		for point: Array in run:
			posts.append(Vector3(point[0], point[1], point[2]))
		for i in posts.size() - 1:
			var a := posts[i]
			var b := posts[i + 1]
			if a.distance_squared_to(b) < .012:
				continue
			_add_span(stone, iron, a, b, wall_height, total_height, historic)
			_add_collision_span(faces, a, b, total_height)
		var closed := posts[0].is_equal_approx(posts[-1])
		for i in posts.size() - int(closed):
			var end_post := not closed and (i == 0 or i == posts.size() - 1)
			var depth := .43 if end_post else (.35 if historic else .28)
			var height := total_height + (.28 if end_post else .10)
			var post := posts[i]
			stone.append(_box_at(post + Vector3.UP * (height * .5 - .09), Vector3(depth, height + .18, depth)))
			stone.append(_box_at(post + Vector3.UP * height, Vector3(depth + .10, .11, depth + .10)))
	_draw_boxes(fence, stone, Art.paint("BridgeStone"))
	_draw_boxes(fence, iron, Art.paint("StreetIron"))
	if not faces.is_empty():
		var body := StaticBody3D.new()
		body.collision_mask = 0
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		fence.add_child(body)


static func _add_span(stone: Array[Transform3D], iron: Array[Transform3D], a: Vector3, b: Vector3,
		wall_height: float, total_height: float, historic: bool) -> void:
	var depth := .31 if historic else .25
	stone.append(_rail(a, b, wall_height * .5 - .10, wall_height + .20, depth))
	stone.append(_rail(a, b, wall_height - .015, .09, depth + .075))
	if historic:
		return
	iron.append(_rail(a, b, wall_height + .06, .075, .065))
	iron.append(_rail(a, b, total_height - .13, .075, .065))
	var pickets := maxi(2, roundi(a.distance_to(b) / .23))
	var picket_height := total_height - wall_height
	for j in range(1, pickets):
		var bottom := a.lerp(b, float(j) / pickets) + Vector3.UP * wall_height
		iron.append(_box_at(bottom + Vector3.UP * picket_height * .5, Vector3(.047, picket_height, .045)))


static func _rail(a: Vector3, b: Vector3, height: float, thickness: float, depth: float) -> Transform3D:
	var along := a.direction_to(b)
	var across := along.cross(Vector3.UP).normalized()
	var up := across.cross(along).normalized()
	var axes := Basis(along * a.distance_to(b), up * thickness, across * depth)
	return Transform3D(axes, (a + b) * .5 + Vector3.UP * height)


static func _box_at(center: Vector3, dimensions: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(dimensions), center)


static func _add_collision_span(faces: PackedVector3Array, a: Vector3, b: Vector3, height: float) -> void:
	var low_a := a - Vector3.UP * .22
	var low_b := b - Vector3.UP * .22
	var high_a := a + Vector3.UP * height
	var high_b := b + Vector3.UP * height
	faces.append_array(PackedVector3Array([low_a, low_b, high_b, low_a, high_b, high_a]))


static func _draw_boxes(parent: Node3D, parts: Array[Transform3D], material: Material) -> void:
	if parts.is_empty():
		return
	var box := BoxMesh.new()
	box.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = box
	batch.instance_count = parts.size()
	for i in parts.size():
		batch.set_instance_transform(i, parts[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	parent.add_child(instance)
