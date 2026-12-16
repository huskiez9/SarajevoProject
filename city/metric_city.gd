extends Node3D

const COLLISION_MARGIN := 72.0
const Custody := preload("res://city/civic/custody_cell.gd")
const VISIBLE_RADIUS := 2
const COMPATIBILITY_RADIUS := 1
const STREAM_INTERVAL := .065
const VIEW_REFRESH_DISTANCE := 110.0
const VIEW_UNLOAD_MARGIN := 155.0
const DISTRICT_PATH := "res://city/districts/"
const ARCHITECTURE_PATH := "res://city/architecture/"
const FRONTAGE_PATH := "res://city/frontages/"
const NEIGHBORHOOD_PATH := "res://city/neighborhoods/"
const SebiljModel := preload("res://city/sebilj.gd")
const Plants := preload("res://city/civic/plants.gd")
const Cemeteries := preload("res://city/civic/cemeteries.gd")
const Civic := preload("res://city/civic/landmarks.gd")
const PedestrianCrowd := preload("res://city/civic/pedestrian_crowd.gd")
const StreetAnimals := preload("res://city/civic/street_animals.gd")
const Market := preload("res://city/civic/market.gd")
const DayDeliveries := preload("res://city/civic/day_deliveries.gd")
const NIGHT_BELL := preload("res://city/audio/civic_night_bell.wav")
const Minimap := preload("res://city/civic/minimap.gd")
const GameMenu := preload("res://city/ui/game_menu.gd")
const Hotbar := preload("res://city/civic/hotbar.gd")
const HudSettings := preload("res://city/ui/hud_settings.gd")
const SupporterThieves := preload("res://city/civic/supporter_thieves.gd")
const Gunplay := preload("res://city/civic/gunplay.gd")
const Gear := preload("res://city/player_gear.gd")
const Stock := preload("res://city/civic/black_market_stock.gd")
const NightHouses := preload("res://city/civic/night_houses.gd")
const Inventory := preload("res://city/ui/inventory.gd")
const ContextHud := preload("res://city/ui/context_hud.gd")
const Atmosphere := preload("res://city/atmosphere.gd")
const StreetLighting := preload("res://city/civic/street_lighting.gd")
const Art := preload("res://city/art.gd")
const RiverMotion := preload("res://city/river_motion.gd")
const WATER_MATERIALS := ["MiljackaWater", "BosnaWater"]
const BUILDING_MATERIALS := ["Facade", "Stone", "Brick", "Industrial", "Bazaar", "Apartment",
	"Commercial", "Institution", "Utility", "Sacred", "CityHall", "PeriodFacade",
	"LargeLime", "LargeStone", "LargeOchre", "LargeBrick", "PresidencyWall", "TheatreWall",
	"BegovaPlaster", "AlipasinaWall", "MagribijaWall", "PaleMosqueStone", "CarevaPlaster", "FerhadijaStone", "SvrzoPlaster", "InatWall", "DespicWall", "MarkaleWall", "AcademyWall", "FlatRoof", "TileRoof", "SlateRoof",
	"WeatheredRoof", "Shed", "Lead", "Copper"]
const DECORATION := ["Paint", "Water", "Door", "ChurchDoor", "MosqueDoor", "ShopGlass", "HistoricGlass", "CivicGlass", "CivicLimestone", "StainedGlass", "RoseGlass", "HallMedallion", "BazaarDisplay", "ArcadeDisplay", "ApotekaDisplay", "ApotekaSign"]

@export var start_in_menu := false

@onready var player: CharacterBody3D = $Player
var available: Dictionary = {}
var loaded: Dictionary = {}
const FAST_TRAVEL := [
	[Custody.STOP, Custody.TRAM_PLATFORM],
	["Sebilj", Vector3(145,49.5,-173)],
	["Vijećnica", Vector3(335,51,-73)],
	["Inat kuća", Vector3(373,46.6,-27)],
	["Baščaršijska džamija", Vector3(149,49.52,-118)],
	["Gazi Husrev-begova džamija", Vector3(-36,49.5,-122)],
	["Katedrala Srca Isusova", Vector3(-321,56.4,-117)],
	["Gradska tržnica", Vector3(-484,50,-70)],
	["Vječna vatra", Vector3(-615,50.7,-83)],
	["Predsjedništvo BiH", Vector3(-1256,48,-64)],
	["Akademija likovnih umjetnosti", Vector3(-955,41.5,201)],
	["Stadion Koševo", Vector3(-1607,71.7,-1844)],
	["Stadion Grbavica", Vector3(-3448,30.59,1109)],
]

var destinations: Array
var atmosphere: Atmosphere
var street_lighting: StreetLighting
var market: Market
var context: ContextHud
var minimap: Minimap
var deliveries: DayDeliveries
var gear: Gear
var gunplay: Gunplay
var thieves: SupporterThieves
var houses: NightHouses
var custody_room: Node3D
var custody_environment: Environment
var previous_supporter_area := ""
var tile_size: int
var center := Vector2i(100000, 100000)
var collision_area := Rect2i()
var visible_radius := VISIBLE_RADIUS
var graphics := HudSettings.new()
var show_ground_detail := true
var camera_distance := float(HudSettings.DEFAULT_RENDER_DISTANCE)
var view_center := Vector2.INF
var view_update := Timer.new()
var stream_time := 0.0
var failed_districts: Dictionary[Vector2i, bool] = {}
var last_safe_position: Vector3
var has_safe_position := false
var understory: Dictionary = {}
var neighborhoods: Dictionary = {}
var loading_queue: Array[Vector2i] = []
var tree_sources: Dictionary = {}
var solid_trees: Dictionary = {}
var tree_collision: StaticBody3D
var last_tree_refresh := Vector3(INF,INF,INF)

func _ready() -> void:
	graphics.load_values()
	view_update.one_shot = true
	view_update.wait_time = .25
	view_update.process_mode = Node.PROCESS_MODE_ALWAYS
	view_update.timeout.connect(func() -> void: _update_districts(_tile_at(player.position), 0.0))
	add_child(view_update)
	var plant_file := "res://city/urban_plants.json"
	if FileAccess.file_exists(plant_file):
		understory = JSON.parse_string(FileAccess.get_file_as_string(plant_file))
	var neighborhood_file := "res://city/neighborhoods.json"
	if FileAccess.file_exists(neighborhood_file):
		neighborhoods = JSON.parse_string(FileAccess.get_file_as_string(neighborhood_file))
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://city/districts.json"))
	tile_size = int(info["tile_size"])
	destinations = info["landmarks"]
	destinations.append([Custody.STATION, "police", Custody.ANCHOR.x, Custody.ANCHOR.y, Custody.ANCHOR.z])
	for site: Dictionary in Cemeteries.SITE_DATA.data:
		var at: Array = site["anchor"]
		destinations.append([site["name"], "cemetery", at[0], at[1], at[2]])
	for row: Array in info["tiles"]:
		available[Vector2i(int(row[0]), int(row[1]))] = row[2]
	var sections: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://city/river_flows.json"))
	player.river_motion = RiverMotion.new(sections, tile_size)
	var horizon := (load("res://city/horizon.glb") as PackedScene).instantiate()
	add_child(horizon)
	var terrain := horizon.get_node("District") as MeshInstance3D
	terrain.set_surface_override_material(0, Art.paint("Green"))
	var spawn: Array = info["spawn"]
	player.position = Vector3(spawn[0], spawn[1], spawn[2])
	player.rotation.y = spawn[3]
	player.spawn = player.position
	last_safe_position = player.position
	_add_atmosphere()
	_apply_graphics(graphics.graphics_level)
	_update_districts(_tile_at(player.position))
	tree_collision = StaticBody3D.new()
	tree_collision.name = "NearbyTreeCollisions"
	add_child(tree_collision)
	player.tram = $TramLine3
	player.tram.atmosphere = atmosphere
	player.tram.rider = player
	player.collision_mask |= player.tram.TRAM_LAYER
	_add_civic_systems()
	_add_hud()
	_update_location()

func _add_atmosphere() -> void:
	atmosphere = Atmosphere.new()
	atmosphere.name = "Atmosphere"
	atmosphere.environment = $WorldEnvironment.environment
	atmosphere.sun = $EveningSun
	atmosphere.running = not start_in_menu
	add_child(atmosphere)
	street_lighting = StreetLighting.new()
	street_lighting.name = "StreetLighting"
	street_lighting.atmosphere = atmosphere
	street_lighting.player = player
	street_lighting.tile_size = tile_size
	add_child(street_lighting)

func _add_civic_systems() -> void:
	Custody.add_wayfinding(self)
	var civic := Civic.new()
	civic.atmosphere = atmosphere
	add_child(civic)
	add_child(Cemeteries.new())
	var animals := StreetAnimals.new()
	animals.player = player
	add_child(animals)
	var crowd := PedestrianCrowd.new()
	crowd.name = "PedestrianCrowd"
	crowd.player = player
	crowd.atmosphere = atmosphere
	add_child(crowd)
	market = Market.new()
	market.player = player
	add_child(market)
	for entry: Array in destinations:
		if str(entry[0]).to_lower() == "sebilj":
			var fountain := SebiljModel.new()
			fountain.name = "Sebilj"
			fountain.position = Vector3(entry[2], float(entry[3]) - 2.25, entry[4])
			add_child(fountain)
			break

func _add_hud() -> void:
	var inventory := Inventory.new()
	inventory.load_values()
	atmosphere.day_number = inventory.current_day
	atmosphere.day_started.connect(inventory.advance_day)
	gear = Gear.new()
	gear.name = "Tools"
	gear.player = player
	gear.inventory = inventory
	player.add_child(gear)
	player.gear = gear
	houses = NightHouses.new()
	houses.name = "NightHouses"
	houses.player = player
	houses.gear = gear
	houses.atmosphere = atmosphere
	houses.street_lighting = street_lighting
	houses.inventory = inventory
	add_child(houses)
	houses.set_door_light_enabled(graphics.graphics_level > 0)
	context = ContextHud.new()
	context.name = "Context"
	$Controls.add_child(context)
	deliveries = DayDeliveries.new()
	deliveries.name = "DayDeliveries"
	deliveries.player = player
	deliveries.atmosphere = atmosphere
	deliveries.inventory = inventory
	deliveries.notice = context.show_notice
	add_child(deliveries)
	var dusk_bell := AudioStreamPlayer.new()
	dusk_bell.stream = NIGHT_BELL
	dusk_bell.volume_db = -24.0
	add_child(dusk_bell)
	atmosphere.night_started.connect(func() -> void:
		dusk_bell.play()
		context.show_notice("Nightfall · Markets open · Rooftop caches available", 6.0))
	atmosphere.fog_arrived.connect(func() -> void: context.show_notice("Mist rolling in · M  Find your scouting target", 6.0))
	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.player = player
	minimap.houses = houses
	minimap.deliveries = deliveries
	$Controls.add_child(minimap)
	var hotbar := Hotbar.new()
	hotbar.name = "Hotbar"
	hotbar.inventory = inventory
	gunplay = Gunplay.new()
	gunplay.name = "Gunplay"
	gunplay.player = player
	gunplay.houses = houses
	add_child(gunplay)
	thieves = SupporterThieves.new()
	thieves.player = player
	add_child(thieves)
	hotbar.gear = gear
	gear.appearance_changed.connect(hotbar.queue_redraw)
	inventory.changed.connect(hotbar.sync_equipment)
	hotbar.slot_changed.connect(gear.equip)
	hotbar.slot_changed.connect(gunplay.equip)
	$Controls.add_child(hotbar)
	hotbar.sync_equipment()
	var layer := CanvasLayer.new()
	layer.name = "Menus"
	layer.layer = $Controls.layer + 1
	add_child(layer)
	var menu := GameMenu.new()
	menu.name = "GameMenu"
	menu.player = player
	menu.hud = $Controls
	menu.minimap = minimap
	menu.travel_sites = FAST_TRAVEL
	menu.travel_to = _fast_travel
	menu.near_ticket_stop = _near_ticket_stop
	menu.make_checkpoint = _checkpoint
	menu.restore_checkpoint = _restore_checkpoint
	menu.enter_custody = _enter_custody
	menu.release_custody = _release_custody
	menu.robbery_recovery = _recover_from_robbery
	menu.travel_stop = _fast_travel_stop
	menu.hotbar = hotbar
	menu.start_in_menu = start_in_menu
	menu.atmosphere = atmosphere
	menu.inventory = inventory
	menu.market = market
	menu.context = context
	menu.houses = houses
	menu.settings = graphics
	menu.graphics_changed.connect(_apply_graphics)
	menu.render_distance_changed.connect(_apply_render_distance)
	layer.add_child(menu)
	gunplay.arrested.connect(menu._caught.bind("Milicija"), CONNECT_DEFERRED)
	gunplay.killed.connect(menu._shot_down, CONNECT_DEFERRED)
	thieves.robbed.connect(func() -> void:
		if not menu._robbed():
			thieves.resolving = false, CONNECT_DEFERRED)

func _apply_graphics(level: int) -> void:
	var preset: Dictionary = HudSettings.GRAPHICS[level]
	var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var next_radius := COMPATIBILITY_RADIUS if level == 0 or compatibility else VISIBLE_RADIUS
	var resize_districts := next_radius != visible_radius
	visible_radius = next_radius
	show_ground_detail = preset.detail
	get_viewport().scaling_3d_scale = preset.resolution
	get_viewport().msaa_3d = Viewport.MSAA_2X if level == 2 and not compatibility else Viewport.MSAA_DISABLED
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level > 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	atmosphere.environment.ssao_enabled = forward_plus and level > 0
	atmosphere.environment.glow_enabled = level > 0
	$EveningSun.shadow_enabled = preset.shadows

	street_lighting.set_active_limit(preset.lights)
	_apply_render_distance(graphics.render_distance)
	if houses != null:
		houses.set_door_light_enabled(level > 0)
	if resize_districts and not loaded.is_empty():
		_update_districts(_tile_at(player.position))
	for coord: Vector2i in loaded:
		_sync_district_detail(loaded[coord], coord)


func _apply_render_distance(meters: int) -> void:
	var next := float(clampi(meters, HudSettings.DISTANCE_MIN, HudSettings.DISTANCE_MAX))
	var changed := next != camera_distance
	camera_distance = next
	$Player/Eyes.far = camera_distance
	$EveningSun.directional_shadow_max_distance = minf(
		HudSettings.GRAPHICS[graphics.graphics_level].shadow_distance, camera_distance * .15)
	if changed and not loaded.is_empty():
		view_update.start()


func _process(delta: float) -> void:
	if is_instance_valid(custody_room):
		return
	gunplay.set_active(houses.enabled and not houses.transitioning and not houses.caught)
	thieves.active = houses.enabled and houses.entered < 0 and not houses.transitioning and not houses.caught \
		and player.ground_available and not thieves.resolving
	context.set_wanted(gunplay.wanted, gunplay.hits, gunplay.blood, gunplay.prompt())
	var current := _tile_at(player.position)
	var activity: String = player.tram_prompt
	if not player.ground_available:
		activity = "District unavailable · see the Godot output"
	if activity.is_empty():
		activity = houses.prompt if houses.blocks_market() else market.market_prompt()
	var courier := deliveries.prompt()
	if not courier.is_empty() and not houses.blocks_market() and (activity.is_empty() or courier.begins_with("Y  ")):
		activity = courier
	if activity.is_empty() and not houses.blocks_market():
		activity = gear.prompt()
	if _near_ticket_stop():
		activity = "T  Tram tickets" if activity.is_empty() else activity + "   ·   T  Tickets"
	elif activity.is_empty() and atmosphere.is_night() and _at_tram_stop():
		activity = "Trams closed until dawn"
	var lamp_action := street_lighting.switch_prompt()
	if not lamp_action.is_empty():
		if activity.is_empty() or not houses.blocks_market():
			activity = lamp_action
		else:
			activity += "   ·   " + lamp_action
	var phase := "MIST IN"
	var phase_end := Atmosphere.DAY_LENGTH
	if atmosphere.is_night():
		phase = "DAWN IN"
		phase_end = Atmosphere.CYCLE_LENGTH
	elif atmosphere.is_mist():
		phase = "NIGHT IN"
		phase_end = Atmosphere.NIGHT_START
	var progress := houses.lock_progress if houses.enabled and not houses.transitioning and not houses.caught else 0.0
	context.set_phase(phase, maxi(0, ceili(phase_end - atmosphere.elapsed)), progress)
	var night_fade := 0.0
	if atmosphere.is_night() and houses.enabled and not houses.caught:
		var until_dawn := Atmosphere.CYCLE_LENGTH - atmosphere.elapsed
		night_fade = minf(smoothstep(0.0, 5.0, atmosphere.elapsed - Atmosphere.NIGHT_START),
			smoothstep(0.0, 7.0, until_dawn))
	var inventory := houses.inventory
	context.set_night_score(inventory.score_for_night(atmosphere.day_number),
		inventory.last_night_score, inventory.best_night_score, night_fade)
	if minimap.reserve_scorebar(context.pursuit_bounds()):
		context.set_minimap_bounds(minimap.get_global_rect())
	context.set_action(activity)
	var exposure := -1
	if street_lighting.tracks_player_exposure() and not houses.transitioning and not houses.caught:
		exposure = int(street_lighting.player_in_lamplight)
	var mist_cover := exposure >= 0 and atmosphere.fog_amount >= .25
	var suspicion := houses.player_suspicion if houses.enabled and not houses.transitioning and not houses.caught else 0.0
	context.set_stealth_status(exposure, mist_cover, suspicion)
	context.set_aiming((Stock.is_hook(gear.item) and not gear.indoor or not gunplay.kind.is_empty())
		and not player.flying and player.tram_car < 0)
	if not gear.message.is_empty():
		context.show_notice(gear.message, 3.6)
		gear.message = ""
	if previous_supporter_area != market.supporter_area:
		previous_supporter_area = market.supporter_area
		if not previous_supporter_area.is_empty():
			context.show_notice(previous_supporter_area, 4.5)
	var changed_tile := current != center
	var here := Vector2(player.position.x, player.position.z)
	if changed_tile or _nearby_collision_area() != collision_area \
			or here.distance_squared_to(view_center) > VIEW_REFRESH_DISTANCE ** 2:
		_update_districts(current)
	_keep_player_on_loaded_ground(current)
	if changed_tile or player.position.distance_squared_to(last_tree_refresh) > 25.0:
		_update_tree_collision(current)
	stream_time -= delta
	if stream_time <= 0.0 and not loading_queue.is_empty():
		_load_district(loading_queue.pop_front(), false)
		stream_time = STREAM_INTERVAL
	if Engine.get_process_frames() % 20 == 0:
		_update_location()

func _tile_at(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / tile_size), floori(point.z / tile_size))

func _nearby_collision_area() -> Rect2i:
	var margin := Vector3(COLLISION_MARGIN, 0.0, COLLISION_MARGIN)
	var corner := _tile_at(player.position - margin)
	var opposite := _tile_at(player.position + margin)
	return Rect2i(corner, opposite - corner + Vector2i.ONE)

func _update_districts(current: Vector2i, unload_margin := VIEW_UNLOAD_MARGIN) -> void:
	center = current
	view_center = Vector2(player.position.x, player.position.z)
	collision_area = _nearby_collision_area()
	loading_queue.clear()
	for coord: Vector2i in loaded.keys():
		if collision_area.has_point(coord):
			continue
		var district: MeshInstance3D = loaded[coord]
		if not _district_in_view(coord, unload_margin):
			_unload_district(coord)
		else:
			_set_district_collidable(district, false)

	# Keep ground and neighboring collision tiles loaded even at the minimum view distance.
	for x in range(collision_area.position.x, collision_area.end.x):
		for z in range(collision_area.position.y, collision_area.end.y):
			_load_district(Vector2i(x, z), true)
	for x in range(-visible_radius, visible_radius + 1):
		for z in range(-visible_radius, visible_radius + 1):
			var coord := center + Vector2i(x, z)
			if not available.has(coord) or failed_districts.has(coord) or loaded.has(coord):
				continue
			if _district_in_view(coord):
				loading_queue.append(coord)
	loading_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _distance_to_district(a) < _distance_to_district(b))


func _district_in_view(coord: Vector2i, margin := 0.0) -> bool:
	var offset := coord - center
	return maxi(absi(offset.x), absi(offset.y)) <= visible_radius \
		and _distance_to_district(coord) <= (camera_distance + margin) ** 2


func _distance_to_district(coord: Vector2i) -> float:
	var lower := Vector2(coord) * tile_size
	var nearest := view_center.clamp(lower, lower + Vector2.ONE * tile_size)
	return view_center.distance_squared_to(nearest)


func _unload_district(coord: Vector2i) -> void:
	var district: MeshInstance3D = loaded.get(coord)
	if district != null:
		remove_child(district)
		district.queue_free()
	loaded.erase(coord)
	tree_sources.erase(coord)

func _reject_district(coord: Vector2i, reason: String) -> void:
	failed_districts[coord] = true
	_unload_district(coord)
	push_warning("District %s skipped until restart: %s" % [coord, reason])

func _keep_player_on_loaded_ground(current: Vector2i) -> void:
	if not failed_districts.has(current):
		player.ground_available = true
		if player.is_on_floor() and loaded.has(current) and houses.entered < 0:
			last_safe_position = player.position
			has_safe_position = true
		return
	if has_safe_position and _tile_at(last_safe_position) != current:
		player.position = last_safe_position
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		context.show_notice("District unavailable", 4.0)
	else:
		player.ground_available = false

func _district_mesh(path: String) -> MeshInstance3D:
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
	if scene == null or not scene.can_instantiate():
		return null
	var model := scene.instantiate()
	if model == null:
		return null
	var instance := model.get_node_or_null("District") as MeshInstance3D
	if instance == null or not instance.mesh is ArrayMesh or instance.mesh.get_surface_count() == 0:
		model.free()
		return null
	model.remove_child(instance)
	model.free()
	Art.apply_mesh_materials(instance)
	return instance

func _load_district(coord: Vector2i, collidable: bool) -> void:
	if failed_districts.has(coord) or not available.has(coord):
		return
	var district: MeshInstance3D = loaded.get(coord)
	if district == null:
		district = _create_district(coord)
		if district == null:
			_reject_district(coord, "mesh resource could not be loaded")
			return
		loaded[coord] = district
	if collidable and not _set_district_collidable(district, true):
		_reject_district(coord, "invalid mesh surface data or unavailable vertex buffers")

func _create_district(coord: Vector2i) -> MeshInstance3D:
	var tile := "%s_%s" % [coord.x, coord.y]
	var base := DISTRICT_PATH + tile
	var district := _district_mesh(base + ".glb")
	if district == null:
		return null
	district.name = "District_" + tile
	add_child(district)
	street_lighting.add_district(district, coord)
	var frontage := _district_mesh(FRONTAGE_PATH + tile + ".glb")
	if frontage != null:
		frontage.name = "StreetFronts"
		district.add_child(frontage)
	var architecture := _district_mesh(ARCHITECTURE_PATH + tile + ".glb")
	if architecture != null:
		architecture.name = "Architecture"
		district.add_child(architecture)
	var rows: Array = []
	if available[coord]:
		rows = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if neighborhoods.has(tile):
		rows.append_array(neighborhoods[tile])
		var overlay_path := NEIGHBORHOOD_PATH + tile + ".glb"
		if ResourceLoader.exists(overlay_path):
			var overlay := _district_mesh(overlay_path)
			if overlay != null:
				overlay.name = "OpenSpaces"
				district.add_child(overlay)
			else:
				push_warning("Could not load neighborhood overlay %s" % overlay_path)
	if not rows.is_empty():
		tree_sources[coord] = rows
		_add_trees(district, rows)
	_sync_district_detail(district, coord)
	return district

func _sync_district_detail(district: MeshInstance3D, coord: Vector2i) -> void:
	var detail := district.get_node_or_null("Understory") as Node3D
	if not show_ground_detail:
		if detail != null:
			district.remove_child(detail)
			detail.queue_free()
		return
	if detail == null:
		var tile := "%s_%s" % [coord.x, coord.y]
		if understory.has(tile):
			detail = Node3D.new()
			detail.name = "Understory"
			district.add_child(detail)
			Plants.understory(detail, understory[tile])

func _set_district_collidable(district: MeshInstance3D, enabled: bool) -> bool:
	if district.has_meta("collision_enabled") == enabled:
		return true
	var overlay := district.get_node_or_null("OpenSpaces") as MeshInstance3D
	var frontage := district.get_node_or_null("StreetFronts") as MeshInstance3D
	if enabled:
		if not _add_collision(district):
			return false
		if overlay != null and not _add_collision(overlay):
			district.remove_child(overlay)
			overlay.queue_free()
			push_warning("Skipping an invalid collision overlay in %s" % district.name)
		if frontage != null:
			_add_frontage_collision(frontage)
		district.set_meta("collision_enabled", true)
	else:
		district.remove_meta("collision_enabled")
		_remove_district_collision(district)
		if overlay != null:
			_remove_district_collision(overlay)
		if frontage != null:
			_remove_district_collision(frontage)
	return true

func _add_frontage_collision(frontage: MeshInstance3D) -> void:
	var mesh := frontage.mesh as ArrayMesh
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface)
		if material != null and material.resource_name == "FrontageDeck":
			var faces := _collision_faces(mesh, surface)
			if not faces.is_empty():
				_attach_collider(frontage, "BuildingCollision", faces, 1 | Gear.BUILDING_LAYER, false)
			return


func _remove_district_collision(district: MeshInstance3D) -> void:
	for label in ["WalkCollision", "BuildingCollision", "WaterQuery"]:
		var body := district.get_node_or_null(label)
		if body:
			district.remove_child(body)
			body.queue_free()

func _add_collision(district: MeshInstance3D) -> bool:
	var mesh := district.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0:
		return false
	var triangles := PackedVector3Array()
	var water := PackedVector3Array()
	var buildings := PackedVector3Array()
	for surface in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var material := mesh.surface_get_material(surface)
		var label := material.resource_name if material else ""
		if label in DECORATION:
			continue
		var faces := _collision_faces(mesh, surface)
		if faces.is_empty():
			return false
		if label in WATER_MATERIALS:
			water.append_array(faces)
		elif label in BUILDING_MATERIALS:
			buildings.append_array(faces)
		else:
			triangles.append_array(faces)
	if not triangles.is_empty():
		_attach_collider(district, "WalkCollision", triangles, 1, false)
	if not buildings.is_empty():
		_attach_collider(district, "BuildingCollision", buildings, 1 | Gear.BUILDING_LAYER, false)
	if not water.is_empty():
		_attach_collider(district, "WaterQuery", water, RiverMotion.WATER_LAYER, true)
	return true

func _collision_faces(mesh: ArrayMesh, surface: int) -> PackedVector3Array:
	var format := mesh.surface_get_format(surface)
	if (format & Mesh.ARRAY_FORMAT_VERTEX) == 0 or (format & Mesh.ARRAY_FLAG_USE_2D_VERTICES) != 0:
		return PackedVector3Array()
	var arrays := mesh.surface_get_arrays(surface)
	if arrays.size() != Mesh.ARRAY_MAX:
		return PackedVector3Array()
	var vertices: Variant = arrays[Mesh.ARRAY_VERTEX]
	if not vertices is PackedVector3Array or vertices.size() != mesh.surface_get_array_len(surface):
		return PackedVector3Array()
	if (format & Mesh.ARRAY_FORMAT_INDEX) == 0:
		return vertices if vertices.size() % 3 == 0 else PackedVector3Array()
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if not indices is PackedInt32Array or indices.size() != mesh.surface_get_array_index_len(surface) or indices.size() % 3 != 0:
		return PackedVector3Array()
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for i in indices.size():
		var index: int = indices[i]
		if index < 0 or index >= vertices.size():
			return PackedVector3Array()
		faces[i] = vertices[index]
	return faces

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

func _enter_custody() -> void:
	if is_instance_valid(custody_room):
		return
	custody_room = Custody.build(self)
	houses.play_jail_latch()
	_land_player(custody_room.position + Vector3(.38, .12, 1.72))
	houses.reset_street_state()
	gunplay.set_active(false)
	gunplay.reset()
	thieves.clear()
	thieves.resolving = false
	gear.set_indoor(true)
	gear.set_process_unhandled_input(false)
	var eyes := $Player/Eyes as Camera3D
	custody_environment = eyes.environment
	var interior := Environment.new()
	interior.background_mode = Environment.BG_COLOR
	interior.background_color = Color("#202624")
	interior.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	interior.ambient_light_color = Color("#c5ccc0")
	interior.ambient_light_energy = .35
	eyes.environment = interior
	player.rotation.y = 0.0
	eyes.rotation.x = -.05
	player.reset_physics_interpolation()


func _release_custody() -> bool:
	if not is_instance_valid(custody_room):
		return false
	var tile := _tile_at(Custody.EXIT)
	var state: Dictionary = await _prepare_relocation(tile)
	var landing := Vector3.INF
	if loaded.has(tile):
		for offset in [Vector3.ZERO, Vector3(2.0, 0, 4.0), Vector3(0, 0, 8.0)]:
			landing = _stop_floor(Custody.EXIT + offset)
			if landing != Vector3.INF:
				break
		if landing == Vector3.INF:
			var stop: int = player.tram.closest_stop_index(Custody.TRAM_PLATFORM)
			if stop >= 0:
				landing = _travel_landing(player.tram.stops[stop])
	var fatal := houses.inventory.fatal_detention
	if landing == Vector3.INF or not houses.inventory.confiscate_cash():
		_finish_relocation(state)
		return false
	if fatal:
		gunplay.magazines.clear()
	$Player/Eyes.environment = custody_environment
	custody_environment = null
	custody_room.queue_free()
	custody_room = null
	houses.play_jail_latch()
	gear.set_indoor(false)
	gear.set_process_unhandled_input(true)
	_land_player(landing)
	var delta: Vector3 = Custody.TRAM_PLATFORM - landing
	player.rotation.y = atan2(-delta.x, -delta.z)
	$Player/Eyes.rotation.x = 0.0
	player.reset_physics_interpolation()
	# Custody is presented as a day served; morning service is available on release.
	atmosphere._advance_clock(atmosphere.CYCLE_LENGTH - atmosphere.elapsed + 24.0)
	atmosphere._apply()
	_finish_relocation(state)
	return true


func _recover_from_robbery() -> bool:
	gunplay.set_active(false)
	var center := Vector2(150.0, -160.0)
	var stops: Array = player.tram.stops.duplicate()
	stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return center.distance_squared_to(Vector2(a.position.x, a.position.z)) \
			> center.distance_squared_to(Vector2(b.position.x, b.position.z)))
	thieves.clear()
	for stop: Dictionary in stops:
		var tile := _tile_at(stop.position)
		if not available.has(tile):
			continue
		var state := await _prepare_relocation(tile)
		var landing := _travel_landing(stop) if loaded.has(tile) else Vector3.INF
		if landing != Vector3.INF:
			var paid := houses.inventory.confiscate_cash()
			if paid:
				_land_player(landing)
				houses.reset_street_state()
				gunplay.reset()
			_finish_relocation(state)
			thieves.resolving = false
			return paid
		_finish_relocation(state)
	thieves.resolving = false
	return false


func _at_tram_stop() -> bool:
	return player.ground_available and not player.flying and player.tram_car < 0 and houses.entered < 0 \
		and player.tram.waiting_stop(player.global_position) >= 0


func _near_ticket_stop() -> bool:
	return not atmosphere.is_night() and _at_tram_stop()


func _checkpoint() -> Dictionary:
	var location: Vector3 = last_safe_position
	if houses.entered >= 0:
		location = houses.exit_position
	elif player.is_on_floor() and not player.flying and player.tram_car < 0:
		location = player.global_position
	return {"position": location, "yaw": player.rotation.y, "elapsed": atmosphere.elapsed,
		"day": atmosphere.day_number, "mist_cycle": true,
		"courier_route": deliveries.active, "courier_day": deliveries.accepted_day}


func _restore_checkpoint(config: ConfigFile, apply_inventory: Callable) -> bool:
	var stored: Variant = config.get_value("world", "position", Vector3.INF)
	if not stored is Vector3 or not stored.is_finite() or not available.has(_tile_at(stored)):
		return false
	var state: Dictionary = await _prepare_relocation(_tile_at(stored))
	var landing := _stop_floor(stored, false) if loaded.has(_tile_at(stored)) else Vector3.INF
	var restored: bool = landing != Vector3.INF and apply_inventory.call(config)
	if restored:
		_land_player(landing)
		player.rotation.y = float(config.get_value("world", "yaw", 0.0))
		player.get_node("Eyes").rotation.x = 0.0
		atmosphere.day_number = maxi(1, int(config.get_value("world", "day", 1)))
		var clock := float(config.get_value("world", "elapsed", 0.0))
		if not config.get_value("world", "mist_cycle", false) and clock >= atmosphere.DAY_LENGTH:
			clock += atmosphere.MIST_LENGTH
		atmosphere.elapsed = fposmod(clock, atmosphere.CYCLE_LENGTH)
		atmosphere._apply()
		houses.reset_street_state()
		gunplay.reset()
		deliveries.restore_assignment(config.get_value("world", "courier_route", -1),
			config.get_value("world", "courier_day", 0))
		player.reset_physics_interpolation()
	_finish_relocation(state)
	return restored


func _prepare_relocation(tile: Vector2i) -> Dictionary:
	view_update.stop()
	var tree := get_tree()
	var state := {"paused": tree.paused, "player_physics": player.is_physics_processing()}
	set_process(false)
	player.set_physics_process(false)
	tree.paused = false
	_load_district(tile, true)
	await tree.physics_frame
	await tree.physics_frame
	return state


func _finish_relocation(state: Dictionary) -> void:
	_update_districts(_tile_at(player.position))
	get_tree().paused = state.paused
	player.set_physics_process(state.player_physics)
	set_process(true)


func _land_player(landing: Vector3) -> void:
	if houses.entered >= 0:
		houses._leave()
	if gear.is_deployed():
		gear._release()
	player.land_fast_travel(landing)
	last_safe_position = landing
	has_safe_position = true


func _fast_travel_stop(site: Vector3) -> String:
	var tram := $TramLine3
	var index: int = tram.closest_stop_index(site)
	return tram.stops[index].name if index >= 0 else ""


func _fast_travel(site: Vector3, pay: Callable) -> Dictionary:
	if atmosphere.is_night():
		return {"error": "Trams are closed until dawn."}
	var tram := $TramLine3
	var stop: int = tram.closest_stop_index(site)
	if stop < 0 or not available.has(_tile_at(site)):
		return {"error": "No tram service for this destination."}
	var platform: Vector3 = tram.stops[stop].position
	var tile := _tile_at(platform)
	var state: Dictionary = await _prepare_relocation(tile)
	var landing := _travel_landing(tram.stops[stop]) if loaded.has(tile) else Vector3.INF
	var result := {"error": "No safe landing at this stop."}
	if landing != Vector3.INF and not pay.call():
		result.error = "Could not pay the fare."
	elif landing != Vector3.INF:
		_land_player(landing)
		var ahead: Vector3 = tram.stop_view(stop, 11.0) + Vector3.UP * 1.55
		var sight: Vector3 = ahead - player.get_node("Eyes").global_position
		player.rotation.y = atan2(-sight.x, -sight.z)
		player.get_node("Eyes").rotation.x = clampf(atan2(sight.y, Vector2(sight.x,sight.z).length()), -.4, .4)
		player.reset_physics_interpolation()
		tram.show_departure(stop)
		result = {"stop": tram.stops[stop].name}
	_finish_relocation(state)
	return result


func _travel_landing(stop: Dictionary) -> Vector3:
	var shelter: Node3D = stop.shelter
	var side: int = stop.side
	# Start below the canopy and use the aisle on the open side of the bench.
	for z in [0.0, -1.35, 1.35]:
		var at := shelter.to_global(Vector3(-side * .33, 0, z))
		var landing := _stop_floor(at)
		if absf(landing.y - at.y) < .25:
			return landing
	# Try pavement past either end or behind the shelter, away from the rails.
	for offset in [Vector3(0,0,-4.0), Vector3(0,0,4.0), Vector3(side*2.1,0,0),
			Vector3(side*2.1,0,-3.4), Vector3(side*2.1,0,3.4), Vector3(side*3.4,0,0)]:
		var landing := _stop_floor(shelter.to_global(offset))
		if landing != Vector3.INF:
			return landing
	return Vector3.INF


func _stop_floor(at: Vector3, exclude_buildings := true) -> Vector3:
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.35, at - Vector3.UP * 2.25,
		3, [player.get_rid()])
	var hit := space.intersect_ray(ray)
	var blocked_layers := 2 | (Gear.BUILDING_LAYER if exclude_buildings else 0)
	if hit.is_empty() or (hit.collider.collision_layer & blocked_layers) != 0:
		return Vector3.INF
	if hit.normal.y < cos(player.floor_max_angle):
		return Vector3.INF
	var feet: Vector3 = hit.position + Vector3.UP * .12
	return feet if player._can_fit_at(feet) else Vector3.INF


func _update_location() -> void:
	var nearest := ""
	var best := 120.0 * 120.0
	var here := Vector2(player.position.x, player.position.z)
	for entry: Array in destinations:
		var target := Vector2(entry[2], entry[4])
		var distance := target.distance_squared_to(here)
		if distance < best:
			best = distance
			nearest = entry[0]
	context.set_location(nearest)
