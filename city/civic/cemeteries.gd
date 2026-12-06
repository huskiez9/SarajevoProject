extends Node3D

const SITE_DATA := preload("res://city/civic/cemeteries.json")
const Fences := preload("res://city/civic/cemetery_fences.gd")
const MEMORIAL := [
	Vector2(-.14, .155), Vector2(.12, .155), Vector2(.15, .109),
	Vector2(.91, .099), Vector2(.96, .125), Vector2(1.04, .109), Vector2(1.18, .003),
]
const HISTORIC := [
	Vector2(-.14, .166), Vector2(.10, .166), Vector2(.14, .113),
	Vector2(.91, .099), Vector2(.97, .151), Vector2(1.03, .128),
	Vector2(1.10, .161), Vector2(1.21, .146), Vector2(1.31, .003),
]
const FOOT := [
	Vector2(-.13, .113), Vector2(.09, .113), Vector2(.12, .085),
	Vector2(.40, .071), Vector2(.51, .003),
]


func _ready() -> void:
	name = "Cemeteries"
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#eeebe0")
	stone.roughness = .89
	stone.vertex_color_use_as_albedo = true
	var memorial := _carve(MEMORIAL, stone)
	var historic := _carve(HISTORIC, stone)
	var foot := _carve(FOOT, stone)
	for site: Dictionary in SITE_DATA.data:
		var cemetery := Node3D.new()
		cemetery.name = site["name"]
		add_child(cemetery)
		Fences.build(cemetery, site["name"], site["historic"])
		var plots: Array = site["graves"]
		var angle: float = site["angle"]
		_place_stones(cemetery, memorial if not site["historic"] else historic, plots, 0, angle, site["historic"])
		_place_stones(cemetery, foot, plots, 3, angle, site["historic"])


func _carve(profile: Array, material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	surface.set_smooth_group(-1)
	const SIDES := 8
	for band in range(profile.size() - 1):
		var bottom: Vector2 = profile[band]
		var top: Vector2 = profile[band + 1]
		for side in SIDES:
			var a := Vector3(cos(TAU * side / SIDES), 0, sin(TAU * side / SIDES))
			var b := Vector3(cos(TAU * (side + 1) / SIDES), 0, sin(TAU * (side + 1) / SIDES))
			var low_a := a * bottom.y + Vector3.UP * bottom.x
			var low_b := b * bottom.y + Vector3.UP * bottom.x
			var high_a := a * top.y + Vector3.UP * top.x
			var high_b := b * top.y + Vector3.UP * top.x
			for vertex: Vector3 in [low_a, low_b, high_b, low_a, high_b, high_a]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()


func _place_stones(parent: Node3D, mesh: Mesh, plots: Array, offset: int, angle: float,
		historic: bool) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = plots.size()
	for index in plots.size():
		var plot: Array = plots[index]
		var variation: float = plot[6]
		var facing := Basis(Vector3.UP, angle + (variation - 2.0) * .045)
		var height := .86 + variation * .071 if historic else .96 + variation * .014
		var at := Vector3(plot[offset], plot[offset + 1], plot[offset + 2])
		batch.set_instance_transform(index, Transform3D(facing.scaled(Vector3(1.0, height, 1.0)), at))
		var tone := .84 + variation * .038 if historic else .94 + variation * .014
		batch.set_instance_color(index, Color(tone, tone, tone))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	parent.add_child(instance)
