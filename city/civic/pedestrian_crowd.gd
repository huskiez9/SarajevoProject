extends Node3D

const ART := preload("res://city/civic/pedestrians.png")
const STREET_LAMPS := preload("res://city/civic/street_lamps.json")
const CELL_SIZE := 48.0
const SPAWN_RADIUS := 83.0
const DESPAWN_RADIUS := 114.0
const MAX_PEDESTRIANS := 40
const NEIGHBORHOOD_DENSITY := 1
const AVENUE_DENSITY := 3
const PARK_DENSITY := 4
const PLAZA_DENSITY := 5
const HEIGHTS := [1.59, 1.70, 1.67, 1.84, 1.80, 1.59, 1.72, 1.24, 1.70, 1.76]
const WALK_SPEEDS := [.79, .86, 1.20, 1.34, 1.14, 1.31, 1.40, 1.27, 1.13, 1.22]
# Public gathering places on the playable map, centered on the pavement.
const PLAZAS := [
	Vector3(144, 49.6, -158), Vector3(88, 49.2, -91), Vector3(339, 50.0, -70),
	Vector3(-327, 53.8, -121), Vector3(-730, 50.2, 107), Vector3(-1785, 44.6, 193),
	Vector3(-2415, 32.1, -245), Vector3(-4435, 20.1, 720), Vector3(-5014, 16.5, 839),
	Vector3(-6590, 7.1, 1118), Vector3(-9776, -1.8, 2734),
	Vector3(-1274.49, 43.23, -85.41), Vector3(-1289.60, 36.91, 164.37),
	Vector3(-2553, 31.19, 217), Vector3(-2930, 29.41, 334),
	Vector3(-4150, 22.41, 627), Vector3(-5642, 13.15, 939),
	Vector3(-3444, 30.60, 1112), Vector3(-1602.5, 71.92, -1847),
]

# The path points follow the park entrances and trackside promenade already built in the city.
const PARK_PATHS := [
	[Vector3(-1720, 95.68, -2044), Vector3(-1726, 95.60, -2058),
		Vector3(-1734, 94.15, -2062), Vector3(-1740, 92.75, -2078),
		Vector3(-1745, 91.55, -2087)],
	[Vector3(-1457, 75.78, -2036), Vector3(-1458, 75.51, -2016),
		Vector3(-1485, 76.09, -2008), Vector3(-1492, 76.08, -1995),
		Vector3(-1499, 76.22, -1981)],
]
const PARK_CLEARINGS := [
	Vector3(-6087.75, 14.55, 1108.16), # Spomen park
]

class Pedestrian extends Node3D:
	var sprite := Sprite3D.new()
	var style: int
	var home: Vector3
	var path := PackedVector3Array()
	var waypoint := 0
	var rest := 0.0
	var stride := 0.0
	var facing := Vector3.FORWARD
	var speed := 1.0

var player: CharacterBody3D
var atmosphere: Node
var rng := RandomNumberGenerator.new()
var seeds: Dictionary[Vector2i, PackedVector3Array] = {}
var public_seeds: Dictionary[Vector2i, PackedVector3Array] = {}
var densities: Dictionary[Vector2i, int] = {}
var groups: Dictionary[Vector2i, Array] = {}
var refresh := 0.0
var actor_count := 0


func _ready() -> void:
	for tile: Array in STREET_LAMPS.data.values():
		for lamp: Array in tile:
			_register_seed(Vector3(lamp[0], lamp[1], lamp[2]))
	_register_avenues()
	for plaza: Vector3 in PLAZAS:
		_register_open_space(plaza, PLAZA_DENSITY)
	for clearing: Vector3 in PARK_CLEARINGS:
		_register_open_space(clearing, PARK_DENSITY)
	for path: Array in PARK_PATHS:
		for index in range(1, path.size()):
			var first: Vector3 = path[index - 1]
			var last: Vector3 = path[index]
			var side := (last - first).cross(Vector3.UP).normalized()
			var length := first.distance_to(last)
			var samples := maxi(1, ceili(length / 4.0))
			for sample in samples + 1:
				var at := first.lerp(last, float(sample) / samples)
				for offset in [-3.0, 0.0, 3.0]:
					_register_seed(at + side * offset, PARK_DENSITY)


func _register_avenues() -> void:
	var tram: Node = player.tram
	for index: int in tram.stops.size():
		var center: Vector3 = tram.stops[index].position
		_register_seed(center, AVENUE_DENSITY)
		# Follow the major streets between stops, sampling pavement to either side of the tracks.
		for distance: float in [-152.0, -115.0, -78.0, -40.0, 0.0, 40.0, 78.0, 115.0, 152.0]:
			var at: Vector3 = tram.stop_view(index, distance)
			var heading: Vector3 = tram.stop_view(index, distance + 3.0) - tram.stop_view(index, distance - 3.0)
			var side := heading.cross(Vector3.UP).normalized()
			for offset in [-13.0, -8.5, 8.5, 13.0]:
				_register_seed(at + side * offset, AVENUE_DENSITY)


func _register_open_space(center: Vector3, density: int) -> void:
	for index in 20:
		var angle := index * 2.39996
		var radius := 3.5 + sqrt(index) * 3.55
		_register_seed(center + Vector3(cos(angle) * radius, 0, sin(angle) * radius), density)


func _register_seed(point: Vector3, density := NEIGHBORHOOD_DENSITY) -> void:
	var cell := _cell(point)
	if not seeds.has(cell):
		seeds[cell] = PackedVector3Array()
	seeds[cell].append(point)
	if density == NEIGHBORHOOD_DENSITY:
		return
	var previous: int = densities.get(cell, 0)
	if density > previous:
		public_seeds[cell] = PackedVector3Array()
		densities[cell] = density
	if density >= previous:
		public_seeds[cell].append(point)


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


func _physics_process(delta: float) -> void:
	if atmosphere.is_night():
		if not groups.is_empty():
			clear()
		return
	if not player.ground_available or player.flying or player.global_position.y > 450.0:
		return
	refresh -= delta
	if refresh <= 0.0:
		refresh = .55
		_populate()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var view := camera.global_position
	for group in groups.values():
		for pedestrian: Pedestrian in group:
			_walk(pedestrian, view, delta)


func clear() -> void:
	for group in groups.values():
		for pedestrian: Pedestrian in group:
			pedestrian.hide()
			pedestrian.queue_free()
	groups.clear()
	actor_count = 0
	refresh = 0.0


func _populate() -> void:
	var at := player.global_position
	var here := Vector2(at.x, at.z)
	for cell in groups.keys():
		var group: Array = groups[cell]
		if group.is_empty():
			groups.erase(cell)
			continue
		var home: Vector3 = group[0].home
		if here.distance_squared_to(Vector2(home.x, home.z)) > DESPAWN_RADIUS ** 2:
			for pedestrian: Pedestrian in group:
				pedestrian.hide()
				pedestrian.queue_free()
			actor_count -= group.size()
			groups.erase(cell)
	if actor_count >= MAX_PEDESTRIANS:
		return
	var center := _cell(at)
	var nearby: Array[Vector2i] = []
	for x in range(-2, 3):
		for y in range(-2, 3):
			nearby.append(center + Vector2i(x, y))
	nearby.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(center) < b.distance_squared_to(center))
	var budget := 8
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = [player.get_rid()]
	for cell in nearby:
		if budget <= 0 or actor_count >= MAX_PEDESTRIANS:
			break
		if not seeds.has(cell):
			continue
		var anchors: PackedVector3Array = seeds[cell]
		var group: Array = groups.get(cell, [])
		var quota: int = densities.get(cell, NEIGHBORHOOD_DENSITY)
		if group.size() >= quota:
			continue
		var styles := PackedInt32Array()
		for pedestrian: Pedestrian in group:
			styles.append(pedestrian.style)
		var public_points: PackedVector3Array = public_seeds.get(cell, PackedVector3Array())
		var attempts := mini(anchors.size() * 2, 12)
		for index in attempts:
			var choices := public_points if not public_points.is_empty() and index < attempts * .67 else anchors
			var anchor := choices[rng.randi_range(0, choices.size() - 1)]
			var point := anchor + Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(-3.0, 3.0))
			var distance := here.distance_squared_to(Vector2(point.x, point.z))
			if distance < 4.5 ** 2 or distance > SPAWN_RADIUS ** 2:
				continue
			var ground := _ground(space, point, excluded, 1.9)
			if ground == Vector3.INF or not _has_room(space, ground, excluded):
				continue
			var occupied := false
			for pedestrian: Pedestrian in group:
				if pedestrian.global_position.distance_squared_to(ground) < 1.8 ** 2:
					occupied = true
					break
			if occupied:
				continue
			var style := rng.randi_range(0, HEIGHTS.size() - 1)
			while styles.has(style):
				style = (style + 1) % HEIGHTS.size()
			var pedestrian := _spawn(ground, style)
			styles.append(style)
			group.append(pedestrian)
			actor_count += 1
			budget -= 1
			if group.size() >= quota or budget <= 0 or actor_count >= MAX_PEDESTRIANS:
				break
		if not group.is_empty():
			groups[cell] = group


func _spawn(point: Vector3, style: int) -> Pedestrian:
	var pedestrian := Pedestrian.new()
	pedestrian.style = style
	pedestrian.home = point
	pedestrian.position = point
	pedestrian.facing = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
	pedestrian.speed = WALK_SPEEDS[style] * rng.randf_range(.88, 1.10)
	pedestrian.rest = rng.randf_range(.1, 1.9)
	var sprite := pedestrian.sprite
	sprite.texture = ART
	sprite.hframes = 4
	sprite.vframes = 3 * HEIGHTS.size()
	sprite.pixel_size = HEIGHTS[style] / 169.5
	sprite.position.y = sprite.pixel_size * 88.0
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.frame = style * 12 + 5
	pedestrian.add_child(sprite)
	add_child(pedestrian)
	return pedestrian


func _walk(pedestrian: Pedestrian, camera: Vector3, delta: float) -> void:
	var walking := false
	if pedestrian.rest > 0.0:
		pedestrian.rest -= delta
	elif pedestrian.path.is_empty():
		_choose_path(pedestrian)
	else:
		var at := pedestrian.global_position
		var goal := pedestrian.path[pedestrian.waypoint]
		var facing := Vector3(goal.x - at.x, 0, goal.z - at.z)
		var step := at.move_toward(goal, pedestrian.speed * delta)
		if step.distance_squared_to(player.global_position) < .78 ** 2:
			pedestrian.path.clear()
			pedestrian.rest = rng.randf_range(.35, .85)
		else:
			if facing.length_squared() > .0001:
				pedestrian.facing = facing.normalized()
			pedestrian.global_position = step
			pedestrian.stride += pedestrian.speed * delta
			walking = true
			if step.is_equal_approx(goal):
				pedestrian.waypoint += 1
				if pedestrian.waypoint == pedestrian.path.size():
					pedestrian.path.clear()
					pedestrian.rest = rng.randf_range(.45, 2.8)
	var view := camera - pedestrian.global_position
	view.y = 0.0
	view = view.normalized()
	var facing_dot := pedestrian.facing.dot(view)
	var row := 1 if facing_dot > .60 else (2 if facing_dot < -.60 else 0)
	pedestrian.sprite.frame = pedestrian.style * 12 + row * 4 + (int(pedestrian.stride * 6.0) % 4 if walking else 1)
	pedestrian.sprite.flip_h = row == 0 and pedestrian.facing.cross(view).y < 0.0


func _choose_path(pedestrian: Pedestrian) -> void:
	var at := pedestrian.global_position
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = [player.get_rid()]
	var direction := (pedestrian.home - at) if at.distance_squared_to(pedestrian.home) > 12.0 ** 2 else pedestrian.facing
	direction.y = 0.0
	for attempt in 7:
		var heading := direction.normalized().rotated(Vector3.UP, rng.randf_range(-1.25, 1.25) if attempt < 4 else rng.randf_range(-PI, PI))
		var length := rng.randf_range(3.8, 9.3)
		var route := PackedVector3Array()
		var previous := at
		for step in 5:
			var next := previous + heading * length / 5.0
			next = _ground(space, next, excluded, .48)
			if next == Vector3.INF or next.distance_squared_to(pedestrian.home) > 20.0 ** 2:
				break
			if not _has_room(space, next, excluded) or not _clear_segment(space, previous, next, excluded):
				break
			route.append(next)
			previous = next
		if route.size() >= 2:
			pedestrian.path = route
			pedestrian.waypoint = 0
			return
	pedestrian.rest = rng.randf_range(.8, 2.0)


func _ground(space: PhysicsDirectSpaceState3D, at: Vector3, excluded: Array[RID], reach: float) -> Vector3:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * reach, at - Vector3.UP * reach, 3, excluded))
	if hit.is_empty() or hit.normal.y < .76 or (hit.collider.collision_layer & 10) != 0:
		return Vector3.INF
	return hit.position + Vector3.UP * .035


func _has_room(space: PhysicsDirectSpaceState3D, at: Vector3, excluded: Array[RID]) -> bool:
	var torso := at + Vector3.UP * .9
	for direction in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var ray := PhysicsRayQueryParameters3D.create(torso, torso + direction * .35, 1, excluded)
		ray.hit_from_inside = true
		if not space.intersect_ray(ray).is_empty():
			return false
	return true


func _clear_segment(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, excluded: Array[RID]) -> bool:
	for level in [.28, 1.06]:
		var height := Vector3.UP * float(level)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + height, to + height, 1, excluded)).is_empty():
			return false
	return true
