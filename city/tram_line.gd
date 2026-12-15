extends Node3D

const Custody := preload("res://city/civic/custody_cell.gd")
const Art := preload("res://city/art.gd")
const FINISH := preload("res://city/tram_finish.gdshader")
const FINISH_TILES := {
	"ashlar": preload("res://city/materials/ashlar.png"),
	"concrete": preload("res://city/materials/concrete.png"),
	"copper": preload("res://city/materials/copper.png"),
	"oak": preload("res://city/materials/oak.png"),
	"setts": preload("res://city/materials/setts.png"),
}
const STOP_STYLES := {
	"old_town": [Color("#745646"), "STARI GRAD", "Baščaršija  /  Vijećnica", "oak", "setts"],
	"civic": [Color("#606b68"), "CENTAR", "Museums  /  City centre", "copper", "ashlar"],
	"west": [Color("#566568"), "NOVI GRAD", "Otoka  /  Stup", "copper", "concrete"],
	"outer": [Color("#606b52"), "ILIDŽA", "Ilidža  /  Bulevar", "oak", "concrete"],
}
const RAILS := preload("res://city/tram_line_3.glb")
const WALK_LAYER := 1
const TRAM_LAYER := 4
const SERVICE_SPEED := 9.4
const STOP_TIME := 12.0
const FIRST_STOP_TIME := 45.0
const BOARDING_RANGE_SQUARED := 4.0 * 4.0
const APPROACH_DISTANCE := 90.0
const DISPATCH_DISTANCE := 85.0
const DISPATCH_CLEARANCE_SQUARED := 260.0 * 260.0
var stops: Array[Dictionary] = []
var wait_time := PackedFloat32Array()
var next_stop := PackedInt32Array()
var docked_at := PackedInt32Array()
var doors: Array[Array] = []
var bodies: Array[AnimatableBody3D] = []
var trains: Array[PathFollow3D] = []
var distances := PackedFloat32Array()
var length := 0.0
var route: Path3D
var arrival_tram: PathFollow3D
var departure_elapsed := 0.0
var atmosphere: Node
var rider: CharacterBody3D
var finishes: Dictionary[String, ShaderMaterial] = {}

func service_open() -> bool:
	return not is_instance_valid(atmosphere) or not atmosphere.is_night()

func _ready() -> void:
	var rails := RAILS.instantiate()
	add_child(rails)
	var mesh := rails.get_node("District") as MeshInstance3D
	Art.apply_mesh_materials(mesh)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://city/tram_line_3.json"))
	route = Path3D.new()
	var guide := Curve3D.new()
	guide.bake_interval = 1.2
	for point: Array in data["positions"]:
		guide.add_point(Vector3(point[0], point[1], point[2]))
	route.curve = guide
	add_child(route)
	length = guide.get_baked_length()
	for stop: Dictionary in data["stops"]:
		var track: Array = stop["track"]
		var progress := fposmod(guide.get_closest_offset(Vector3(track[0],track[1],track[2])), length)
		stops.append({"name": stop["name"], "progress": progress, "platform": stop["platform"],
			"platform_y": stop.get("platform_y"), "foundation_y": stop.get("foundation_y")})
	var station_track := guide.get_closest_offset(Custody.TRAM_TRACK)
	var platform := Custody.TRAM_PLATFORM
	stops.append({"name": Custody.STOP, "progress": fposmod(station_track, length),
		"platform": [platform.x, platform.z], "platform_y": platform.y, "foundation_y": platform.y - 1.10})
	stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.progress < b.progress)
	var marker := PathFollow3D.new()
	marker.rotation_mode = PathFollow3D.ROTATION_Y
	route.add_child(marker)
	for stop in stops:
		marker.progress = stop.progress
		var stand: Array = stop.platform
		var platform_y: float = marker.position.y+.22 if stop.platform_y == null else stop.platform_y
		stop["position"] = Vector3(stand[0], platform_y, stand[1])
		var bottom: float = platform_y-.96 if stop.foundation_y == null else stop.foundation_y
		stop["foundation_depth"] = maxf(.20,platform_y-bottom)
		stop["side"] = 1 if (stop.position-marker.position).dot(marker.basis.x) > 0.0 else -1
		_build_stop(stop, marker.basis)
	marker.queue_free()
	for i in 5:
		var train := PathFollow3D.new()
		train.rotation_mode = PathFollow3D.ROTATION_Y
		train.cubic_interp = false
		route.add_child(train)
		var seed := fposmod(float(data["near_spawn"]) - 18.0 + i * length / 5.0, length)
		var destination := 0
		for j in stops.size():
			if stops[j].progress >= seed:
				destination = j
				break
		var initial_stop := -1
		if i == 0:
			for j in stops.size():
				if stops[j].name == "Baščaršija":
					initial_stop = j
					seed = stops[j].progress
					destination = (j+1)%stops.size()
					break
		distances.append(seed)
		wait_time.append(FIRST_STOP_TIME if initial_stop >= 0 else 0.0)
		next_stop.append(destination)
		docked_at.append(initial_stop)
		train.progress = seed
		_build_car(train, i)
		trains.append(train)

func _physics_process(delta: float) -> void:
	if is_instance_valid(arrival_tram):
		departure_elapsed += delta
		arrival_tram.progress += minf(SERVICE_SPEED, 2.6 + departure_elapsed * 2.7) * delta
		if departure_elapsed >= 7.0:
			arrival_tram.queue_free()
			arrival_tram = null
	var open := service_open()
	for i in trains.size():
		# Let the last passenger reach a stop, then suspend all movement until dawn.
		if not open and (not is_instance_valid(rider) or rider.tram_car != i):
			continue
		if wait_time[i] > 0.0:
			wait_time[i] = maxf(wait_time[i]-delta,0.0)
			_pose_doors(i, clampf(wait_time[i]*2.0,0.0,1.0))
			if wait_time[i] == 0.0:
				docked_at[i] = -1
			continue
		var step := SERVICE_SPEED*delta
		if not stops.is_empty():
			var stop := stops[next_stop[i]]
			var remaining := fposmod(stop.progress - distances[i], length)
			step = minf(step, maxf(1.1, sqrt(2.0*2.3*remaining))*delta)
			if remaining <= step:
				distances[i] = stop.progress
				trains[i].progress = distances[i]
				docked_at[i] = next_stop[i]
				wait_time[i] = STOP_TIME
				next_stop[i] = (next_stop[i]+1)%stops.size()
				continue
		distances[i] = fposmod(distances[i]+step,length)
		trains[i].progress = distances[i]

func closest_stop_index(at: Vector3) -> int:
	var closest := -1
	var best := INF
	for i in stops.size():
		var point: Vector3 = stops[i].position
		var distance := Vector2(point.x - at.x, point.z - at.z).length_squared()
		if distance < best:
			best = distance
			closest = i
	return closest


func stop_view(stop: int, distance_ahead: float) -> Vector3:
	var offset := fposmod(float(stops[stop].progress) + distance_ahead, length)
	return route.to_global(route.curve.sample_baked(offset))


func show_departure(stop: int) -> void:
	if is_instance_valid(arrival_tram):
		arrival_tram.queue_free()
	var start := float(stops[stop].progress)
	# Use a service car when one already occupies the same track segment.
	for i in trains.size():
		if absf(wrapf(distances[i] - start, -length * .5, length * .5)) < 9.0:
			var ahead := maxf(6.0, wrapf(distances[i] - start, -length * .5, length * .5))
			distances[i] = fposmod(start + ahead, length)
			trains[i].progress = distances[i]
			trains[i].reset_physics_interpolation()
			wait_time[i] = 0.0
			_pose_doors(i, 0.0)
			docked_at[i] = -1
			if next_stop[i] == stop:
				next_stop[i] = (stop + 1) % stops.size()
			arrival_tram = null
			return
	arrival_tram = PathFollow3D.new()
	arrival_tram.name = "DepartingTram"
	arrival_tram.rotation_mode = PathFollow3D.ROTATION_Y
	arrival_tram.cubic_interp = false
	route.add_child(arrival_tram)
	arrival_tram.progress = start + 6.0
	_build_car(arrival_tram, 0, false)
	departure_elapsed = 0.0


func _pose_doors(car: int, amount: float) -> void:
	var stop := docked_at[car]
	for index in doors[car].size():
		var door := doors[car][index] as Node3D
		var side := -1 if index < 2 else 1
		var opening := amount if stop >= 0 and stops[stop].side == side else 0.0
		door.position.z = (.27+opening*.49)*(-1 if index%2 == 0 else 1)

func boarding_car(at: Vector3) -> int:
	if not service_open():
		return -1
	var nearest := -1
	var best := BOARDING_RANGE_SQUARED
	for car in trains.size():
		var stop := docked_at[car]
		if stop < 0 or wait_time[car] <= .40:
			continue
		var distance := at.distance_squared_to(stops[stop].position)
		if distance < best:
			best = distance
			nearest = car
	return nearest

func waiting_stop(at: Vector3) -> int:
	var nearest := -1
	var best := BOARDING_RANGE_SQUARED
	for index in stops.size():
		var distance := at.distance_squared_to(stops[index].position)
		if distance < best:
			best = distance
			nearest = index
	return nearest

func call_tram(stop: int, from: Vector3) -> bool:
	if not service_open() or stop < 0 or stop >= stops.size() or length <= 0.0:
		return false
	var progress: float = stops[stop].progress
	var available_car := -1
	var farthest := DISPATCH_CLEARANCE_SQUARED
	for car in trains.size():
		if docked_at[car] == stop and wait_time[car] > .40:
			return true
		var remaining := fposmod(progress - distances[car], length)
		var next_progress: float = stops[next_stop[car]].progress
		var until_next := fposmod(next_progress - distances[car], length)
		# A dispatched car can skip the requested platform on its way to a different stop.
		if remaining < APPROACH_DISTANCE and (next_stop[car] == stop or (remaining > .40 and until_next < remaining)):
			return true
		var distance := from.distance_squared_to(trains[car].global_position)
		if distance > farthest:
			available_car = car
			farthest = distance
	if available_car < 0:
		return false
	wait_time[available_car] = 0.0
	docked_at[available_car] = -1
	_pose_doors(available_car, 0.0)
	next_stop[available_car] = stop
	distances[available_car] = fposmod(progress - DISPATCH_DISTANCE, length)
	trains[available_car].progress = distances[available_car]
	trains[available_car].reset_physics_interpolation()
	return true

func ride_position(car: int) -> Vector3:
	return trains[car].to_global(Vector3(0,.74,.22))

func ride_heading(car: int) -> float:
	return trains[car].global_rotation.y

func ride_status(car: int) -> String:
	var stop := docked_at[car]
	if stop >= 0:
		return "Line 3 · %s    Space  Hop off" % stops[stop].name
	if stops.is_empty():
		return "Line 3    Space  Hop off"
	return "Line 3 · Next stop %s    Space  Hop off" % stops[next_stop[car]].name

func safe_exit(car: int, player: CharacterBody3D) -> Dictionary:
	var train := trains[car]
	var excluded: Array[RID] = [player.get_rid(), bodies[car].get_rid()]
	var space := player.get_world_3d().direct_space_state
	var stop := docked_at[car]
	var candidates: Array[Vector3] = []
	if stop >= 0:
		var platform: Vector3 = stops[stop].position
		candidates.append(platform+train.global_basis.z*2.66)
		candidates.append(platform-train.global_basis.z*2.66)
	for offset in [Vector3(2.3,0,0),Vector3(-2.3,0,0),Vector3(3.1,0,1.2),Vector3(-3.1,0,1.2)]:
		candidates.append(train.to_global(offset))
	for position in candidates:
		var ray := PhysicsRayQueryParameters3D.create(position+Vector3.UP*1.0,position-Vector3.UP*1.55,3,excluded)
		var landing := space.intersect_ray(ray)
		if landing.is_empty() or landing.normal.y < .75 or (landing.collider.collision_layer & 2) != 0:
			continue
		var capsule := player.get_node("Capsule") as CollisionShape3D
		var location: Vector3 = landing.position + Vector3.UP*.10
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule.shape
		query.transform = Transform3D(Basis.IDENTITY, location + capsule.position)
		query.collision_mask = WALK_LAYER | TRAM_LAYER
		query.exclude = excluded
		if space.intersect_shape(query,1).is_empty():
			return {"position": location}
	return {}

func _finish(tile: String, tint: Color, wear: float, metal: float, scale: float) -> ShaderMaterial:
	var key := "%s:%s:%.3f:%.3f:%.3f" % [tile, tint.to_html(), wear, metal, scale]
	if not finishes.has(key):
		var material := ShaderMaterial.new()
		material.shader = FINISH
		material.set_shader_parameter("finish", FINISH_TILES[tile])
		material.set_shader_parameter("paint", tint)
		material.set_shader_parameter("weathering", wear)
		material.set_shader_parameter("metal", metal)
		material.set_shader_parameter("tile_meters", scale)
		finishes[key] = material
	return finishes[key]


func _stop_style(stop: Dictionary) -> Array:
	var east: float = stop.position.x
	if east > -630.0:
		return STOP_STYLES.old_town
	if east > -3300.0:
		return STOP_STYLES.civic
	if east < -8700.0:
		return STOP_STYLES.outer
	return STOP_STYLES.west


func _build_stop(stop: Dictionary, heading: Basis) -> void:
	var station := Node3D.new()
	station.position = stop.position
	station.basis = heading
	add_child(station)
	stop["shelter"] = station
	var style := _stop_style(stop)
	var iron := _finish("copper", style[0], .64, .38, .81)
	var seat := _finish(style[3], Color("#766555"), .80, .03, 1.18)
	var stone := _finish(style[4], Color("#9b9180"), .79, .0, 1.75)
	var trim := _finish("copper", Color("#ad9a75"), .61, .24, .82)
	var side: int = stop.side
	var depth: float = stop.foundation_depth
	_solid_box(station,Vector3(1.46,depth,6.45),Vector3(0,-depth*.5,0),stone)
	_solid_box(station,Vector3(.15,2.39,4.3),Vector3(side*.62,1.19,0),iron)
	_solid_box(station,Vector3(1.45,.16,4.45),Vector3(0,2.37,0),iron)
	for z in [-1.28, 0.0, 1.28]:
		_piece(station, Vector3(1.38,.034,.038), Vector3(0,2.27,z),trim)
	for z in [-2.08,2.08]:
		_solid_box(station,Vector3(.11,2.29,.11),Vector3(-side*.58,1.145,z),iron)
	_solid_box(station,Vector3(.39,.11,2.0),Vector3(side*.35,.49,0),seat)
	for z in [-.76,.76]:
		_solid_box(station,Vector3(.21,.49,.16),Vector3(side*.36,.245,z),iron)
	_piece(station, Vector3(.032,.35,3.30), Vector3(side*.305,2.17,0), iron)
	_piece(station, Vector3(.021,.57,1.26), Vector3(side*.525,1.20,-1.26), trim)
	var notice := Label3D.new()
	notice.visibility_range_end = 40.0
	notice.font = Art.STREET_FONT
	notice.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	notice.text = "%s\n%s\nLINE 3 · TRAMVAJ" % [style[1], style[2]]
	notice.font_size = 33
	notice.pixel_size = .0026
	notice.modulate = Color("#ead7b0")
	notice.outline_modulate = Color("#483b2e")
	notice.position = Vector3(side*.505,1.20,-1.26)
	notice.rotation.y = -side*PI*.5
	station.add_child(notice)
	var sign := Label3D.new()
	sign.visibility_range_end = 85.0
	sign.font = Art.STREET_FONT
	sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	sign.text = "3  ·  " + stop.name
	sign.font_size = 44
	var sign_width := Art.STREET_FONT.get_string_size(sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sign.font_size).x
	sign.pixel_size = minf(.005, 3.10 / maxf(1.0, sign_width))
	sign.modulate = Color("#ccba93")
	sign.outline_modulate = Color("#352b24")
	sign.position = Vector3(side*.282,2.17,0)
	sign.rotation.y = -side*PI*.5
	sign.double_sided = true
	station.add_child(sign)

func _solid_box(root: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var prop := _piece(root,size,at,material)
	prop.create_convex_collision()

func _build_car(train: Node3D, number: int, service_car := true) -> void:
	var steel := _finish("copper", Color("#414949"), .92, .49, .86)
	var fleet := [Color("#82433a"), Color("#626d5c"), Color("#765044")]
	var bodywork := _finish("copper", fleet[number % fleet.size()], .76, .28, 1.15)
	var wood := _finish("oak", Color("#6d5240"), .78, .0, 1.02)
	var cream := _finish("copper", Color("#c5b392"), .63, .15, 1.3)
	var roof := _finish("concrete", Color("#6e6e65"), .85, .12, 1.4)
	_piece(train, Vector3(2.12, .4, 7.3), Vector3(0,.53,0), steel)
	var headlamp := _signal_material(Color("#ead19b"), Color("#af7438"))
	var tail_lamp := _signal_material(Color("#aa5447"), Color("#762a1f"))
	var glazing := StandardMaterial3D.new()
	glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glazing.albedo_color = Color(.56,.63,.58,.38)
	glazing.albedo_texture = Art.texture_file("historic_glass")
	glazing.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	glazing.roughness = .38
	if service_car:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = TRAM_LAYER
		body.collision_mask = 0
		train.add_child(body)
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.18,2.70,7.36)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position.y = 1.52
		body.add_child(collider)
		bodies.append(body)
	var leaves: Array[Node3D] = []
	for side in [-1,1]:
		for z in [-2.04,2.04]:
			_piece(train,Vector3(.12,.83,2.97),Vector3(side*.97,1.14,z),bodywork)
			_piece(train,Vector3(.035,.91,2.97),Vector3(side*.97,2.07,z),glazing)
			_piece(train,Vector3(.36,.13,2.65),Vector3(side*.67,1.15,z),cream)
			_piece(train,Vector3(.068,.42,2.65),Vector3(side*.83,1.39,z),wood)
		_piece(train,Vector3(1.97,.87,.09),Vector3(0,1.14,side*3.52),bodywork)
		_piece(train,Vector3(1.94,.95,.034),Vector3(0,2.07,side*3.52),glazing)
		for direction in [-1,1]:
			var door := Node3D.new()
			door.position = Vector3(side*.98,0,direction*.27)
			train.add_child(door)
			_piece(door,Vector3(.095,1.00,.52),Vector3(0,1.22,0),bodywork)
			_piece(door,Vector3(.058,.69,.45),Vector3(0,2.04,0),glazing)
			_piece(door,Vector3(.10,.93,.048),Vector3(0,2.07,direction*.23),cream)
			leaves.append(door)
	if service_car:
		doors.append(leaves)
	_piece(train,Vector3(1.90,.07,6.96),Vector3(0,.745,0),wood)
	_piece(train,Vector3(.055,.06,5.7),Vector3(0,2.50,0),steel)
	_piece(train, Vector3(2.17, .24, 7.38), Vector3(0,2.70,0), cream)
	_piece(train, Vector3(1.95, .21, 6.95), Vector3(0,2.88,0), roof)
	for side in [-1, 1]:
		for z in [-3.48,-2.50,-1.52,-.57,.57,1.52,2.50,3.48]:
			_piece(train, Vector3(.09, 1.13, .095), Vector3(side*1.02,2.06,z), cream)
		for z in [-2.03,2.03]:
			_piece(train, Vector3(.062, .13, 2.95), Vector3(side*1.04,1.52,z), cream)
		_piece(train, Vector3(.82, .16, .17), Vector3(0,2.35,side*3.54), wood)
		for x in [-.66,.66]:
			var lamp := headlamp if side < 0 else tail_lamp
			_piece(train, Vector3(.245,.227,.070), Vector3(x,1.12,side*3.56), steel)
			_piece(train, Vector3(.177,.163,.065), Vector3(x,1.12,side*3.61), lamp)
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
	var service := "ILIDŽA – BAŠČARŠIJA"
	for end in [-1,1]:
		_piece(train,Vector3(1.42,.27,.07),Vector3(0,2.56,end*3.57),steel)
		var sign := Label3D.new()
		sign.font = Art.STREET_FONT
		sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		sign.visibility_range_end = 95.0
		sign.text = "3  "+service
		sign.font_size = 57
		var sign_width := Art.STREET_FONT.get_string_size(sign.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sign.font_size).x
		sign.pixel_size = minf(.0025, 1.33 / maxf(1.0, sign_width))
		sign.modulate = Color("#d0b383")
		sign.outline_size = 0
		sign.position = Vector3(0,2.56,end*3.62)
		sign.rotation.y = 0.0 if end > 0 else PI
		train.add_child(sign)
	var pole := _piece(train, Vector3(.05, 1.28, .05), Vector3(0,3.43,.20 if number%2==0 else -.20), steel)
	pole.rotation.x = -.38

func _signal_material(tint: Color, glow: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = glow
	return material


func _piece(root: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var prop := MeshInstance3D.new()
	prop.mesh = box
	prop.position = at
	root.add_child(prop)
	return prop
