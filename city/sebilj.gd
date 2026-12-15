extends Node3D

const Art := preload("res://city/art.gd")
const Finish := preload("res://city/tram_finish.gdshader")
const ROOF_PROFILE := [
	Vector2(1.79, 2.85), Vector2(1.82, 2.91), Vector2(1.68, 3.00),
	Vector2(1.43, 3.16), Vector2(1.13, 3.36), Vector2(.81, 3.62),
	Vector2(.53, 3.88), Vector2(.32, 4.03), Vector2(.16, 4.13),
	Vector2(.055, 4.23),
]

var display_materials: Dictionary[String, Material] = {}
var ornament: Dictionary[Material, Array] = {}


func _ready() -> void:
	scale.y = 1.34
	var stone := _finish("Trim", preload("res://city/materials/ashlar.png"), Color("#ada395"), .88, .0, 1.23)
	var wood := _finish("DarkWood", preload("res://city/materials/oak.png"), Color("#654739"), .79, .0, .92)
	var metal := _finish("Copper", preload("res://city/materials/copper.png"), Color("#738279"), .84, .28, 1.14)
	var brass := _finish("Metal", preload("res://city/materials/copper.png"), Color("#8c7950"), .66, .49, .64)
	var water: Material = Art.paint("Water") if not display_materials.has("Water") else display_materials["Water"]
	_ring(3.16, 3.20, .52, Vector3(0, -.11, 0), stone, 8, true)
	_ring(2.79, 2.83, .18, Vector3(0, .24, 0), stone)
	_ring(1.82, 1.86, .59, Vector3(0, .62, 0), stone, 8, true)
	_ring(1.82, 1.82, .09, Vector3(0, .891, 0), stone)
	_ring(1.06, 1.13, .82, Vector3(0, 1.30, 0), wood, 8, true)
	_ring(.80, 1.06, .79, Vector3(0, 2.10, 0), wood)
	for index in 8:
		_build_bay(index, stone, wood, brass, water)
	_ring(1.61, 1.37, .21, Vector3(0, 2.70, 0), wood)
	_ring(1.80, 1.63, .083, Vector3(0, 2.83, 0), wood)
	_build_roof(metal, brass)
	_flush_ornament()


func _finish(key: String, tile: Texture2D, color: Color, wear: float, metallic: float, meters: float) -> Material:
	if display_materials.has(key):
		return display_materials[key]
	var material := ShaderMaterial.new()
	material.shader = Finish
	material.set_shader_parameter("finish", tile)
	material.set_shader_parameter("paint", color)
	material.set_shader_parameter("weathering", wear)
	material.set_shader_parameter("metal", metallic)
	material.set_shader_parameter("tile_meters", meters)
	return material


func _build_bay(index: int, stone: Material, wood: Material, brass: Material, water: Material) -> void:
	var corner := _radial(index * TAU / 8.0)
	var other := _radial((index + 1) * TAU / 8.0)
	var direction := (corner + other).normalized()
	var a := corner * 1.31
	var b := other * 1.31
	_ring(.085, .115, 1.71, a + Vector3.UP * 1.76, wood, 8, true)
	_ring(.114, .122, .16, a + Vector3.UP * .96, stone)
	_ring(.126, .103, .13, a + Vector3.UP * 2.52, wood)
	_beam(a + Vector3.UP * 2.52, b + Vector3.UP * 2.52, .08, wood)
	var left := a.lerp(b, .10)
	var right := a.lerp(b, .90)
	_beam(left + Vector3.UP * 1.59, right + Vector3.UP * 1.59, .075, wood)
	var last := _arch_point(left, right, 0.0)
	for j in range(1, 13):
		var point := _arch_point(left, right, j / 12.0)
		_beam(last, point, .076, wood)
		last = point
	for column in range(7):
		var at := left.lerp(right, column / 6.0)
		_beam(at + Vector3.UP * 1.63, _arch_point(left, right, column / 6.0), .024, wood)
	for height in [1.81, 1.98, 2.13]:
		_beam(left + Vector3.UP * height, right + Vector3.UP * height, .018, wood)
	for column in range(5):
		var near := a.lerp(b, .11 + column * .17) * 1.16
		_beam(near + Vector3.UP * 2.75, near + Vector3.UP * 2.62 - direction * .046, .055, wood)
	if index in [1, 5]:
		_build_basin(direction, stone, brass, water)


func _arch_point(left: Vector3, right: Vector3, fraction: float) -> Vector3:
	var rise := sin(fraction * PI) * .30 + (1.0 - absf(2.0 * fraction - 1.0)) * .095
	return left.lerp(right, fraction) + Vector3.UP * (2.15 + rise)


func _build_basin(direction: Vector3, stone: Material, brass: Material, water: Material) -> void:
	var bowl := direction * 1.24
	_ring(.44, .29, .29, bowl + Vector3.UP * 1.01, stone, 16, true)
	_ring(.395, .395, .014, bowl + Vector3.UP * 1.152, water, 16)
	var rim := TorusMesh.new()
	rim.inner_radius = .368
	rim.outer_radius = .452
	rim.rings = 16
	rim.ring_segments = 8
	rim.material = stone
	var part := MeshInstance3D.new()
	part.mesh = rim
	part.position = bowl + Vector3.UP * 1.167
	add_child(part)
	var spout := direction * 1.23 + Vector3.UP * 1.46
	_beam(direction * .97 + Vector3.UP * 1.46, spout, .044, brass)
	_beam(spout, spout - Vector3.UP * .09, .043, brass)
	var cross := direction.cross(Vector3.UP) * .057
	_beam(spout - cross - direction * .12, spout + cross - direction * .12, .025, brass)


func _build_roof(metal: Material, brass: Material) -> void:
	for index in range(1, ROOF_PROFILE.size()):
		var lower: Vector2 = ROOF_PROFILE[index - 1]
		var upper: Vector2 = ROOF_PROFILE[index]
		_ring(upper.x, lower.x, upper.y - lower.y, Vector3.UP * (upper.y + lower.y) * .5, metal, 32)
		for seam in range(16):
			var radial := _radial(seam * TAU / 16.0)
			_beam(radial * (lower.x + .006) + Vector3.UP * lower.y,
				radial * (upper.x + .006) + Vector3.UP * upper.y, .019, metal)
	_ring(.075, .105, .105, Vector3.UP * 4.25, brass, 16)
	_ring(.092, .078, .11, Vector3.UP * 4.34, brass, 16)
	_ring(.025, .071, .12, Vector3.UP * 4.45, brass, 16)


func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _beam(start: Vector3, end: Vector3, thickness: float, material: Material) -> void:
	var direction := end - start
	var up := Vector3.FORWARD if absf(direction.normalized().y) > .98 else Vector3.UP
	var basis := Basis.looking_at(direction, up).scaled_local(Vector3(thickness, thickness, direction.length()))
	if not ornament.has(material):
		ornament[material] = []
	ornament[material].append(Transform3D(basis, (start + end) * .5))


func _flush_ornament() -> void:
	for material: Material in ornament:
		var shape := BoxMesh.new()
		shape.size = Vector3.ONE
		shape.material = material
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = shape
		var transforms: Array = ornament[material]
		batch.instance_count = transforms.size()
		for index in transforms.size():
			batch.set_instance_transform(index, transforms[index])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		add_child(instance)
	ornament.clear()


func _ring(top: float, bottom: float, height: float, at: Vector3, material: Material, sides := 8, solid := false) -> void:
	var part := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 0
	shape.material = material
	part.mesh = shape
	part.position = at
	add_child(part)
	if solid and display_materials.is_empty():
		part.create_convex_collision()
