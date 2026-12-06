extends Node3D

const Art := preload("res://city/art.gd")
const RAILS := preload("res://city/tram_line_3.glb")
var trains: Array[PathFollow3D] = []
var distances := PackedFloat32Array()
var length := 0.0

func _ready() -> void:
	var rails := RAILS.instantiate()
	add_child(rails)
	var mesh := rails.get_node("District") as MeshInstance3D
	for surface in mesh.mesh.get_surface_count():
		var label := mesh.mesh.surface_get_material(surface).resource_name
		mesh.set_surface_override_material(surface, Art.paint(label))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://city/tram_line_3.json"))
	var route := Path3D.new()
	var guide := Curve3D.new()
	guide.bake_interval = 1.2
	for point: Array in data["positions"]:
		guide.add_point(Vector3(point[0], point[1], point[2]))
	route.curve = guide
	add_child(route)
	length = guide.get_baked_length()
	for i in 5:
		var train := PathFollow3D.new()
		train.rotation_mode = PathFollow3D.ROTATION_Y
		train.cubic_interp = false
		route.add_child(train)
		distances.append(fposmod(float(data["near_spawn"]) - 54.0 + i * length / 5.0, length))
		train.progress = distances[i]
		_build_car(train, i)
		trains.append(train)

func _process(delta: float) -> void:
	for i in trains.size():
		distances[i] = fposmod(distances[i] + delta * 9.4, length)
		trains[i].progress = distances[i]

func _build_car(train: Node3D, number: int) -> void:
	var steel := Art.paint("TramSteel")
	var wood := Art.paint("DarkWood")
	var glass := Art.paint("ShopGlass")
	var cream := Art.paint("BayPlaster")
	var roof := Art.paint("Lead")
	_piece(train, Vector3(2.12, .4, 7.3), Vector3(0,.53,0), steel)
	_piece(train, Vector3(2.03, .89, 7.11), Vector3(0,1.13,0), wood)
	_piece(train, Vector3(2.0, 1.02, 7.03), Vector3(0,2.08,0), glass)
	_piece(train, Vector3(2.17, .24, 7.38), Vector3(0,2.70,0), cream)
	_piece(train, Vector3(1.95, .21, 6.95), Vector3(0,2.88,0), roof)
	for side in [-1, 1]:
		for bay in range(8):
			_piece(train, Vector3(.09, 1.13, .095), Vector3(side*1.02,2.06,-3.48+bay*.99), cream)
		_piece(train, Vector3(.062, .13, 7.20), Vector3(side*1.04,1.52,0), cream)
		_piece(train, Vector3(.82, .16, .17), Vector3(0,2.35,side*3.54), wood)
		for x in [-.66,.66]:
			var lamp := StandardMaterial3D.new()
			lamp.albedo_color = Color("#e6bd77")
			lamp.emission_enabled = true
			lamp.emission = Color("#b17e39")
			_piece(train, Vector3(.19,.18,.087), Vector3(x,1.12,side*3.59), lamp)
		for z in [-2.11,2.11]:
			var wheel := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = .36
			cylinder.bottom_radius = .36
			cylinder.height = .19
			cylinder.radial_segments = 10
			cylinder.material = steel
			wheel.mesh = cylinder
			wheel.rotation.z = PI*.5
			wheel.position = Vector3(side*.77,.36,z)
			train.add_child(wheel)
	var sign := Label3D.new()
	sign.text = "3"
	sign.font_size = 39
	sign.pixel_size = .008
	sign.position = Vector3(0,2.35,3.64)
	train.add_child(sign)
	var pole := _piece(train, Vector3(.05, 1.28, .05), Vector3(0,3.43,.20 if number%2==0 else -.20), steel)
	pole.rotation.x = -.38

func _piece(root: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var prop := MeshInstance3D.new()
	prop.mesh = box
	prop.position = at
	root.add_child(prop)
	return prop
