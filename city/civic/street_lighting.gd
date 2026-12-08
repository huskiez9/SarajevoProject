extends Node3D

const Art := preload("res://city/art.gd")
const DATA := preload("res://city/civic/street_lamps.json")
const GLASS_SHADER := preload("res://city/civic/lamp_glass.gdshader")
const MAX_ACTIVE_LIGHTS := 20
const ACTIVE_RADIUS := 145.0

var tile_size: int
var atmosphere: Node
var lamps: Array[SpotLight3D] = []
var glass: ShaderMaterial
var refresh := 0.0
var active_limit := MAX_ACTIVE_LIGHTS


func _ready() -> void:
	glass = ShaderMaterial.new()
	glass.shader = GLASS_SHADER
	for i in MAX_ACTIVE_LIGHTS:
		var lamp := SpotLight3D.new()
		lamp.light_color = Color("#ffc17c")
		lamp.spot_range = 19.0
		lamp.spot_angle = 55.0
		lamp.spot_angle_attenuation = 1.35
		lamp.spot_attenuation = 1.36
		lamp.light_specular = .15
		lamp.shadow_enabled = false
		lamp.hide()
		lamps.append(lamp)
		add_child(lamp)


func add_district(district: Node3D, coord: Vector2i) -> void:
	var rows: Array = _rows(coord)
	if rows.is_empty():
		return
	var poles: Array[Transform3D] = []
	var fixtures: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	for row: Array in rows:
		var foot := Vector3(row[0], row[1], row[2])
		var direction := Basis(Vector3.UP, row[3])
		var height: float = row[4]
		var arm := _arm(height)
		var head := foot + Vector3.UP * height + direction.z * arm
		poles.append(Transform3D(Basis.from_scale(Vector3(.14, height, .14)), foot + Vector3.UP * height * .5))
		poles.append(Transform3D(Basis.from_scale(Vector3(.27, .43, .27)), foot + Vector3.UP * .17))
		fixtures.append(Transform3D(direction * Basis.from_scale(Vector3(.08, .08, arm)),
			foot + Vector3.UP * height + direction.z * arm * .5))
		fixtures.append(Transform3D(direction * Basis.from_scale(Vector3(.31, .17, .44)), head))
		bulbs.append(Transform3D(direction * Basis.from_scale(Vector3(.24, .079, .35)), head - Vector3.UP * .097))
	var pole := CylinderMesh.new()
	pole.radial_segments = 7
	pole.rings = 0
	pole.height = 1.0
	pole.top_radius = .43
	pole.bottom_radius = .50
	_batch(district, pole, Art.paint("StreetIron"), poles)
	_batch(district, BoxMesh.new(), Art.paint("StreetIron"), fixtures)
	_batch(district, BoxMesh.new(), glass, bulbs)


func set_active_limit(value: int) -> void:
	active_limit = clampi(value, 0, lamps.size())
	for index in range(active_limit, lamps.size()):
		lamps[index].hide()
	refresh = 0.0


func _process(delta: float) -> void:
	refresh -= delta
	if refresh > 0.0:
		return
	refresh = .24
	var energy := smoothstep(.12, .86, float(atmosphere.night_amount)) * 2.45
	var camera := get_viewport().get_camera_3d()
	if energy < .015 or camera == null:
		for lamp: SpotLight3D in lamps:
			lamp.hide()
		return
	var here := camera.global_position
	var tile := Vector2i(floori(here.x / tile_size), floori(here.z / tile_size))
	var candidates: Array[Array] = []
	for x in range(tile.x - 1, tile.x + 2):
		for z in range(tile.y - 1, tile.y + 2):
			for row: Array in _rows(Vector2i(x, z)):
				var at := Vector3(row[0], row[1] + float(row[4]), row[2])
				var distance := here.distance_squared_to(at)
				if distance < ACTIVE_RADIUS * ACTIVE_RADIUS:
					candidates.append([distance, at, row[3], row[4]])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var visible_count := mini(candidates.size(), active_limit)
	for index in visible_count:
		var row: Array = candidates[index]
		var toward := Basis(Vector3.UP, row[2]).z
		var lamp := lamps[index]
		lamp.global_position = row[1] + toward * _arm(row[3]) - Vector3.UP * .18
		lamp.look_at(lamp.global_position + Vector3.DOWN + toward * .24)
		lamp.light_energy = energy * 1.20 * lerpf(1.0, .55,
			smoothstep(ACTIVE_RADIUS * .65, ACTIVE_RADIUS, sqrt(row[0])))
		lamp.show()
	for index in range(visible_count, lamps.size()):
		lamps[index].hide()


func _rows(coord: Vector2i) -> Array:
	return DATA.data.get("%d_%d" % [coord.x, coord.y], [])


func _arm(height: float) -> float:
	return .48 if height < 5.0 else 1.02


func _batch(parent: Node3D, mesh: PrimitiveMesh, material: Material, poses: Array[Transform3D]) -> void:
	mesh.material = material
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = poses.size()
	for i in poses.size():
		instances.set_instance_transform(i, poses[i])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = instances
	batch.visibility_range_end = 900.0
	if material == glass:
		batch.name = "StreetlampEmitters"
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)
