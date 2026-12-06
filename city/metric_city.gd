extends Node3D

const DISTRICT_PATH := "res://city/districts/"
const SebiljModel := preload("res://city/sebilj.gd")
const Art := preload("res://city/art.gd")
const RiverMotion := preload("res://city/river_motion.gd")
const WATER_MATERIALS := ["MiljackaWater", "BosnaWater"]
const DECORATION := ["Paint", "Water", "Door", "ChurchDoor", "MosqueDoor", "ShopGlass", "HistoricGlass", "StainedGlass", "Trim", "HallTrim", "DarkWood", "RoseGlass", "HallMedallion"]

@onready var player: CharacterBody3D = $Player
@onready var location_hint: Label = $Controls/Guide/Location
var available: Dictionary = {}
var loaded: Dictionary = {}
var materials: Dictionary = {}
var destinations: Array
var tile_size: int
var center := Vector2i(100000, 100000)
var loading_queue: Array[Vector2i] = []

func _ready() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://city/districts.json"))
	tile_size = int(info["tile_size"])
	destinations = info["landmarks"]
	for row: Array in info["tiles"]:
		available[Vector2i(int(row[0]), int(row[1]))] = row[2]
	for name: String in Art.TEXTURES:
		materials[name] = Art.paint(name)
	for name: String in WATER_MATERIALS:
		materials[name] = Art.paint(name)
	var sections: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://city/river_flows.json"))
	player.river_motion = RiverMotion.new(sections)
	var horizon := (load("res://city/horizon.glb") as PackedScene).instantiate()
	add_child(horizon)
	var terrain := horizon.get_node("District") as MeshInstance3D
	terrain.set_surface_override_material(0, materials["Green"])
	var spawn: Array = info["spawn"]
	player.position = Vector3(spawn[0], spawn[1], spawn[2])
	player.rotation.y = spawn[3]
	player.spawn = player.position
	_update_districts(_tile_at(player.position))
	for entry: Array in destinations:
		if str(entry[0]).to_lower() == "sebilj":
			var fountain := SebiljModel.new()
			fountain.name = "Sebilj"
			fountain.position = Vector3(entry[2], float(entry[3]) - 2.25, entry[4])
			add_child(fountain)
	_update_location()

func _process(_delta: float) -> void:
	var current := _tile_at(player.position)
	if current != center:
		_update_districts(current)
	if not loading_queue.is_empty():
		_load_district(loading_queue.pop_front(), false)
	if Engine.get_process_frames() % 20 == 0:
		_update_location()

func _tile_at(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / tile_size), floori(point.z / tile_size))

func _update_districts(current: Vector2i) -> void:
	center = current
	loading_queue.clear()
	for coord: Vector2i in loaded.keys():
		var distance := coord - center
		if absi(distance.x) > 2 or absi(distance.y) > 2:
			loaded[coord].queue_free()
			loaded.erase(coord)
	for x in range(-2, 3):
		for z in range(-2, 3):
			var coord := center + Vector2i(x, z)
			if not available.has(coord):
				continue
			if absi(x) <= 1 and absi(z) <= 1:
				_load_district(coord, true)
			elif not loaded.has(coord):
				loading_queue.append(coord)

func _load_district(coord: Vector2i, collidable: bool) -> void:
	var district: MeshInstance3D
	if loaded.has(coord):
		district = loaded[coord]
	else:
		var base := DISTRICT_PATH + str(coord.x) + "_" + str(coord.y)
		var scene := load(base + ".glb") as PackedScene
		var model := scene.instantiate()
		district = model.get_node("District") as MeshInstance3D
		model.remove_child(district)
		model.free()
		district.name = "District_%s_%s" % [coord.x, coord.y]
		for surface in district.mesh.get_surface_count():
			var label := district.mesh.surface_get_material(surface).resource_name
			district.set_surface_override_material(surface, materials[label])
		add_child(district)
		loaded[coord] = district
		if available[coord]:
			_add_trees(district, base + ".json")
	if collidable and not district.has_node("WalkCollision"):
		_add_collision(district)

func _add_collision(district: MeshInstance3D) -> void:
	var triangles := PackedVector3Array()
	var water := PackedVector3Array()
	for surface in district.mesh.get_surface_count():
		var label := district.mesh.surface_get_material(surface).resource_name
		if label in DECORATION:
			continue
		var arrays := district.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var faces := PackedVector3Array()
		faces.resize(indices.size())
		for i in indices.size():
			faces[i] = vertices[indices[i]]
		if label in WATER_MATERIALS:
			water.append_array(faces)
		else:
			triangles.append_array(faces)
	_attach_collider(district, "WalkCollision", triangles, 1, false)
	if not water.is_empty():
		_attach_collider(district, "WaterQuery", water, RiverMotion.WATER_LAYER, true)

func _attach_collider(district: Node3D, label: String, faces: PackedVector3Array,
		layer: int, two_sided: bool) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = two_sided
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	district.add_child(body)

func _add_trees(district: MeshInstance3D, path: String) -> void:
	var trees: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
	var trunk := CylinderMesh.new()
	trunk.radial_segments = 5
	trunk.rings = 0
	trunk.top_radius = .12
	trunk.bottom_radius = .23
	trunk.height = 1.0
	var canopy := SphereMesh.new()
	canopy.radial_segments = 8
	canopy.rings = 4
	canopy.radius = .5
	canopy.height = 1.0
	var crowns := [[], [], []]
	for tree: Array in trees:
		var species := posmod(hash(Vector2(tree[0], tree[2])), 10)
		var shape := 0 if species < 5 else (1 if species < 8 else 2)
		crowns[shape].append(tree)
	var needle := CylinderMesh.new()
	needle.radial_segments = 7
	needle.rings = 0
	needle.bottom_radius = .50
	needle.top_radius = .055
	needle.height = 1.0
	_tree_batch(district, trees, trunk, -1)
	_tree_batch(district, crowns[0], canopy, 0)
	_tree_batch(district, crowns[1], canopy.duplicate() as PrimitiveMesh, 1)
	_tree_batch(district, crowns[2], needle, 2)

func _tree_batch(district: MeshInstance3D, trees: Array, mesh: PrimitiveMesh, form: int) -> void:
	if trees.is_empty():
		return
	var canopy := form >= 0
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = Art.texture_file("leaf_detail" if canopy else "layered_bark")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = 1.0
	mesh.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	var parts := 1 if form < 0 else (3 if form != 1 else 2)
	batch.instance_count = trees.size() * parts
	var palettes := [Color("#e3e8c7"), Color("#c8dfba"), Color("#e4c29a"), Color("#b5c993"), Color("#d9d8ac")]
	for index in trees.size():
		var tree: Array = trees[index]
		var height := clampf(tree[3], 2.5, 22.0)
		var seed := posmod(hash(Vector2(tree[0],tree[2])), 31)
		var color: Color = palettes[seed % palettes.size()] if canopy else Color("#dccab7")
		if form == 2:
			color = Color("#b5c8ab").lerp(color, .31)
		var position := Vector3(tree[0], tree[1], tree[2])
		for part in parts:
			var taper := 1.0 - float(part) * .18
			var scaling := Vector3(1.16, height * .61, 1.16)
			var offset := Vector3.UP * height * .29
			match form:
				0:
					var angle := float(seed) * .67 + float(part) * 2.4
					var satellite := float(part != 0)
					var width := height * (.59 - satellite * .18)
					scaling = Vector3(width, height * (.62 - satellite * .20), width)
					offset = Vector3(cos(angle) * satellite * .22, .70 - .12 * satellite, sin(angle) * satellite * .22) * height
				1:
					scaling = Vector3(.27, .75, .25) * height * taper
					offset = Vector3(.027 * float(part), .61 + .16 * float(part), .0) * height
				2:
					scaling = Vector3(.40, .48, .40) * height * taper
					offset = Vector3.UP * (.49 + .17 * float(part)) * height
			var id := index * parts + part
			var yaw := Basis(Vector3.UP, float(seed) * .35)
			batch.set_instance_transform(id, Transform3D(yaw.scaled_local(scaling), position + offset))
			var brightness := .83 + float(seed) / 132.0 - float(part) * .036
			batch.set_instance_color(id, Color(color.r * brightness, color.g * brightness, color.b * brightness))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	district.add_child(instance)

func _update_location() -> void:
	var nearest := ""
	var best := 120.0
	for entry: Array in destinations:
		var target := Vector2(entry[2], entry[4])
		var distance := target.distance_to(Vector2(player.position.x, player.position.z))
		if distance < best:
			best = distance
			nearest = entry[0]
	location_hint.text = "" if nearest.is_empty() else "%s  ·  %d m" % [nearest, roundi(best)]
