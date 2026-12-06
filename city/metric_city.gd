extends Node3D

const DISTRICT_PATH := "res://city/districts/"
const NEIGHBORHOOD_PATH := "res://city/neighborhoods/"
const SebiljModel := preload("res://city/sebilj.gd")
const Plants := preload("res://city/civic/plants.gd")
const Civic := preload("res://city/civic/landmarks.gd")
const StreetAnimals := preload("res://city/civic/street_animals.gd")
const Market := preload("res://city/civic/market.gd")
const Minimap := preload("res://city/civic/minimap.gd")
const Art := preload("res://city/art.gd")
const RiverMotion := preload("res://city/river_motion.gd")
const WATER_MATERIALS := ["MiljackaWater", "BosnaWater"]
const DECORATION := ["Paint", "Water", "Door", "ChurchDoor", "MosqueDoor", "ShopGlass", "HistoricGlass", "StainedGlass", "RoseGlass", "HallMedallion", "BazaarDisplay", "ArcadeDisplay", "ApotekaDisplay", "ApotekaSign"]

@onready var player: CharacterBody3D = $Player
@onready var location_hint: Label = $Controls/Guide/Location
var available: Dictionary = {}
var loaded: Dictionary = {}
var materials: Dictionary = {}
var destinations: Array
var tile_size: int
var center := Vector2i(100000, 100000)
var understory: Dictionary = {}
var neighborhoods: Dictionary = {}
var loading_queue: Array[Vector2i] = []
var tree_sources: Dictionary = {}
var solid_trees: Dictionary = {}
var tree_collision := StaticBody3D.new()
var last_tree_refresh := Vector3(INF,INF,INF)

func _ready() -> void:
	var plant_file := "res://city/urban_plants.json"
	if FileAccess.file_exists(plant_file):
		understory = JSON.parse_string(FileAccess.get_file_as_string(plant_file))
	var neighborhood_file := "res://city/neighborhoods.json"
	if FileAccess.file_exists(neighborhood_file):
		neighborhoods = JSON.parse_string(FileAccess.get_file_as_string(neighborhood_file))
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
	add_child(Civic.new())
	var animals := StreetAnimals.new()
	animals.player = player
	add_child(animals)
	var market := Market.new()
	market.player = player
	market.guide = $Controls/Guide
	add_child(market)
	var minimap := Minimap.new()
	minimap.player = player
	$Controls.add_child(minimap)
	$Controls.add_child(preload("res://city/civic/hotbar.gd").new())
	player.tram = $TramLine3
	player.collision_mask |= 4
	tree_collision.name = "NearbyTreeCollisions"
	add_child(tree_collision)
	for entry: Array in destinations:
		if str(entry[0]).to_lower() == "sebilj":
			var fountain := SebiljModel.new()
			fountain.name = "Sebilj"
			fountain.position = Vector3(entry[2], float(entry[3]) - 2.25, entry[4])
			add_child(fountain)
	_update_location()

func _process(_delta: float) -> void:
	var current := _tile_at(player.position)
	$Controls/Guide/Tram.text = player.tram_prompt
	$Controls/Guide/Tram.visible = not player.tram_prompt.is_empty()
	if current != center:
		_update_districts(current)
	if player.position.distance_squared_to(last_tree_refresh) > 25.0:
		_update_tree_collision(current)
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
			tree_sources.erase(coord)
	for x in range(-2, 3):
		for z in range(-2, 3):
			var coord := center + Vector2i(x, z)
			if not available.has(coord):
				continue
			if absi(x) <= 1 and absi(z) <= 1:
				_load_district(coord, true)
			elif not loaded.has(coord):
				loading_queue.append(coord)

func _district_mesh(path: String) -> MeshInstance3D:
	var scene := load(path) as PackedScene
	var model := scene.instantiate()
	var mesh := model.get_node("District") as MeshInstance3D
	model.remove_child(mesh)
	model.free()
	for surface in mesh.mesh.get_surface_count():
		var label := mesh.mesh.surface_get_material(surface).resource_name
		mesh.set_surface_override_material(surface, materials[label])
	return mesh

func _load_district(coord: Vector2i, collidable: bool) -> void:
	var district: MeshInstance3D
	if loaded.has(coord):
		district = loaded[coord]
	else:
		var tile := "%s_%s" % [coord.x, coord.y]
		var base := DISTRICT_PATH + tile
		district = _district_mesh(base + ".glb")
		district.name = "District_" + tile
		add_child(district)
		loaded[coord] = district
		var rows: Array = []
		if available[coord]:
			rows = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
		if neighborhoods.has(tile):
			rows.append_array(neighborhoods[tile])
			var overlay_path := NEIGHBORHOOD_PATH + tile + ".glb"
			if ResourceLoader.exists(overlay_path):
				var overlay := _district_mesh(overlay_path)
				overlay.name = "OpenSpaces"
				district.add_child(overlay)
		if not rows.is_empty():
			tree_sources[coord] = rows
			_add_trees(district, rows)
		if understory.has(tile):
			Plants.understory(district, understory[tile])
	if collidable and not district.has_node("WalkCollision"):
		_add_collision(district)
		var overlay := district.get_node_or_null("OpenSpaces") as MeshInstance3D
		if overlay:
			_add_collision(overlay)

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

func _update_tree_collision(center_tile: Vector2i) -> void:
	last_tree_refresh = player.position
	var nearby: Dictionary = {}
	for x in range(center_tile.x-1,center_tile.x+2):
		for z in range(center_tile.y-1,center_tile.y+2):
			for tree: Array in tree_sources.get(Vector2i(x,z), []):
				var root := Vector3(tree[0],tree[1],tree[2])
				if root.distance_squared_to(player.position) > 22.0*22.0:
					continue
				nearby[root] = true
				if solid_trees.has(root):
					continue
				var height := clampf(tree[3],2.5,22.0)
				var shape := CylinderShape3D.new()
				shape.radius = clampf(height*.029,.12,.43)
				shape.height = height*.42+.20
				var collider := CollisionShape3D.new()
				collider.shape = shape
				collider.position = root + Vector3.UP*(height*.21-.10)
				tree_collision.add_child(collider)
				solid_trees[root] = collider
	for root: Vector3 in solid_trees.keys():
		if not nearby.has(root):
			solid_trees[root].queue_free()
			solid_trees.erase(root)

func _add_trees(district: MeshInstance3D, trees: Array) -> void:
	var species := [[], [], []]
	for tree: Array in trees:
		var selection := posmod(hash(Vector2(tree[0], tree[2])), 10)
		var form := 0 if selection < 5 else (1 if selection < 8 else 2)
		species[form].append(tree)
	for form in species.size():
		Plants.trees(district, species[form], form)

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
