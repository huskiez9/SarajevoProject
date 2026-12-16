extends Node3D

signal caught_by_guard(location: String)

const Art := preload("res://city/art.gd")
const Stock := preload("res://city/civic/black_market_stock.gd")
const MarketUpgrades := preload("res://city/civic/market_upgrades.gd")
const Inventory := preload("res://city/ui/inventory.gd")
const Gear := preload("res://city/player_gear.gd")
const Sprites := preload("res://city/ui/tool_sprites.gd")
const ENTRANCES := preload("res://city/civic/house_entries.json")
const HouseLoot := preload("res://city/civic/house_loot.gd")
const Heists := preload("res://city/civic/landmark_heists.gd")
const LandmarkGuard := preload("res://city/civic/landmark_guard.gd")
const HeistRooms := preload("res://city/civic/heist_rooms.gd")
const HeistTransition := preload("res://city/ui/heist_transition.gd")
# Central doors for the housing districts, ordered west to east.
const MARKET_DISTRICT_CENTERS := [
	Vector2(-4802.34, 178.53), Vector2(-4243.39, 781.05), Vector2(-3325.33, 1525.0),
	Vector2(-2708.65, 954.81), Vector2(-2611.33, 137.2), Vector2(-1972.22, -1315.66),
	Vector2(-1642.98, -41.12), Vector2(-1205.61, -1103.86), Vector2(-710.81, 152.28),
	Vector2(245.81, -147.01),
]
const MARKET_DOORS_PER_DISTRICT := 4
const MARKET_DISTRICT_REACH := 750.0
const CACHE_COUNT := 3
const ACTIVE_HOUSE_PHASES := 7
const LOCK_CLICK := preload("res://city/audio/lock_click.wav")
const JAIL_LATCH := preload("res://city/audio/jail_latch.wav")
const SCOUT_REACH := 7.0
const SCOUT_LOCK_SCALE := .70
const HOLD_TIME := 1.65
const LANDMARK_HOLD_TIME := 2.8
const PATROL_RADIUS := 32.0
const STREET_PATROL_RADIUS := 65.0
const STREET_PATROL_SPACING := 132.0
const PATROL_RETRY_MS := 1600
const REACH := 2.35
const MOSQUE := "Baščaršijska džamija"
const MOSQUE_ENTRANCE := [149.0, 49.52, -116.6, PI]

var player: CharacterBody3D
var transitioning := false
var transition: HeistTransition
var grounded_heists: Dictionary = {}
var guards: Dictionary[int, LandmarkGuard] = {}
var indoor_guards: Array[LandmarkGuard] = []
var failed_routes: Dictionary[int, int] = {}
var patrol_refresh := 0.0
var street_patrols: Array[Dictionary] = []
var patrol_stop_count := -1
var caught := false
var guard_warning := false
var guard_chasing := false
var guard_investigating := false
var player_suspicion := 0.0
var street_lighting: Node
var pending_noises := PackedVector4Array()
var previous_camera_environment: Environment
var inventory: Inventory
var gear: Gear
var atmosphere: Node
var enabled := false
var prompt := ""
var active := -1
var entered := -1
var exit_position := Vector3.ZERO
var exit_yaw := 0.0
var markers: Array[Node3D] = []
var room: Node3D
var props: Array[Node3D] = []
var loot_points: Array[Vector3] = []
var held_time := 0.0
var lock_progress := 0.0
var scout_at := -1
var scout_requested := false
var was_down := false
var interaction_audio := AudioStreamPlayer.new()
var door_light: OmniLight3D
var door_light_enabled := true
var street_markers_active := false
var market_night := 0
var market_districts: Array[PackedInt32Array] = []
var market_sites: Dictionary[int, bool] = {}
var market_floor: ShaderMaterial
var market_sweep: ShaderMaterial


func _ready() -> void:
	add_child(interaction_audio)
	player.noise_emitted.connect(_hear_player_noise)
	inventory.changed.connect(_apply_market_upgrades)
	_apply_market_upgrades()
	var floor_ring := QuadMesh.new()
	floor_ring.size = Vector2(1.78, 1.78)
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://city/civic/door_halo.gdshader")
	floor_ring.material = glow
	var raised_ring := CylinderMesh.new()
	raised_ring.top_radius = .61
	raised_ring.bottom_radius = .61
	raised_ring.height = .64
	raised_ring.radial_segments = 36
	raised_ring.rings = 0
	raised_ring.cap_top = false
	raised_ring.cap_bottom = false
	var sweep := ShaderMaterial.new()
	sweep.shader = glow.shader
	sweep.set_shader_parameter("vertical", true)
	raised_ring.material = sweep
	market_floor = glow.duplicate()
	market_sweep = sweep.duplicate()
	for material in [market_floor, market_sweep]:
		material.set_shader_parameter("halo_low", Color("#ff302c"))
		material.set_shader_parameter("halo_high", Color("#ff8271"))
	_build_market_districts()
	var entrances: Array = ENTRANCES.data + [MOSQUE_ENTRANCE]
	for job: Array in Heists.JOBS:
		entrances.append(job[2])
	for row: Array in entrances:
		var marker := Node3D.new()
		marker.position = Vector3(row[0], row[1] + .11, row[2])
		marker.rotation.y = row[3]
		marker.hide()
		add_child(marker)
		markers.append(marker)
		var ring := _piece(marker, floor_ring, Vector3(0, 0, -.35))
		ring.rotation.x = -PI * .5
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rim := _piece(marker, raised_ring, Vector3(0, .32, -.35))
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door_light = OmniLight3D.new()
	door_light.light_color = Color("#ffbf4d")
	door_light.light_energy = .46
	door_light.omni_range = 3.7
	door_light.shadow_enabled = false
	door_light.hide()
	add_child(door_light)
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	transition = HeistTransition.new()
	layer.add_child(transition)
	transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_market_districts() -> void:
	var points := PackedVector2Array()
	for entry: Array in ENTRANCES.data:
		points.append(Vector2(entry[0], entry[2]))
	var centers := MARKET_DISTRICT_CENTERS
	for district in centers.size():
		market_districts.append(PackedInt32Array())
	for index in points.size():
		var nearest := 0
		for district in range(1, centers.size()):
			if points[index].distance_squared_to(centers[district]) < points[index].distance_squared_to(centers[nearest]):
				nearest = district
		market_districts[nearest].append(index)
	for district in market_districts.size():
		var ranked: Array[Array] = []
		for index in market_districts[district]:
			var worst := 0.0
			for neighbor in market_districts[district]:
				worst = maxf(worst, points[index].distance_squared_to(points[neighbor]))
			ranked.append([worst, index])
		ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var doors := PackedInt32Array()
		for rank in mini(ranked.size(), MARKET_DOORS_PER_DISTRICT):
			if rank > 1 and ranked[rank][0] > MARKET_DISTRICT_REACH * MARKET_DISTRICT_REACH:
				break
			doors.append(ranked[rank][1])
		var rng := RandomNumberGenerator.new()
		rng.seed = 34709 + district * 2311
		for i in range(doors.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var previous := doors[i]
			doors[i] = doors[j]
			doors[j] = previous
		market_districts[district] = doors


func _select_night_markets() -> void:
	if market_night == atmosphere.day_number:
		return
	market_night = atmosphere.day_number
	for index in market_sites:
		markers[index].get_child(0).material_override = null
		markers[index].get_child(1).material_override = null
	market_sites.clear()
	for district in market_districts:
		if district.is_empty():
			continue
		var index := district[posmod(market_night - 1, district.size())]
		market_sites[index] = true
		markers[index].get_child(0).material_override = market_floor
		markers[index].get_child(1).material_override = market_sweep


func market_positions() -> PackedVector2Array:
	var points := PackedVector2Array()
	if atmosphere.is_night():
		_select_night_markets()
		for index in market_sites:
			var at := markers[index].global_position
			points.append(Vector2(at.x, at.z))
	return points


func set_door_light_enabled(value: bool) -> void:
	door_light_enabled = value
	if not value:
		door_light.hide()


func lootable_positions(center: Vector2, radius: float, limit := -1) -> PackedVector2Array:
	var points := PackedVector2Array()
	if not atmosphere.is_night():
		return points
	_select_night_markets()
	var nearby: Array[Array] = []
	for index in markers.size():
		if market_sites.has(index):
			continue
		var at := markers[index].global_position
		var point := Vector2(at.x, at.z)
		var distance := point.distance_squared_to(center)
		if distance <= radius * radius and _eligible(index) and (not _is_heist(index) or _job_index(index) == next_job()):
			nearby.append([distance, point])
	nearby.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for index in (nearby.size() if limit < 0 else mini(limit, nearby.size())):
		points.append(nearby[index][1])
	return points


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_B and enabled and not transitioning and not caught \
			and atmosphere.is_mist() and scout_at >= 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		scout_requested = true
		get_viewport().set_input_as_handled()


func trade_site() -> int:
	if enabled and not caught and not transitioning and entered < 0 and atmosphere.is_night() and market_sites.has(active):
		return active
	return -1


func _apply_market_upgrades() -> void:
	player.footfall_scale = MarketUpgrades.QUIET_FOOTFALL_SCALE if inventory.items.has(Stock.FELT) else 1.0


func _physics_process(delta: float) -> void:
	if not enabled or transitioning or caught:
		return
	scout_at = -1
	lock_progress = 0.0
	var down := Input.is_physical_key_pressed(KEY_E)
	var pressed := down and not was_down
	was_down = down
	if entered >= 0:
		_update_indoor_patrols(delta)
		if not caught:
			_update_inside(pressed)
	else:
		_update_patrols(delta)
		if not caught:
			_update_street(Input.is_physical_key_pressed(KEY_P), delta, pressed)
	if scout_requested and scout_at >= 0:
		var key := _scout_key(_job_index(scout_at))
		if not inventory.claimed.has(key):
			var recorded := inventory.record_activity(key)
			gear.message = "Entrance scouted · This lock opens 30% faster tonight" if recorded else "Could not save scouting notes"
	scout_requested = false
	pending_noises.clear()
	if not caught and guard_warning:
		var warning := "Guard watching · C  Toggle Sneak"
		if guard_chasing:
			warning = "Guard chasing · Shift  Run"
		elif guard_investigating:
			warning = "Guard investigating noise · Keep quiet"
		prompt = warning if prompt.is_empty() else prompt + "   ·   " + warning


func _hear_player_noise(origin: Vector3, radius: float) -> void:
	if enabled and not transitioning and not caught and atmosphere.is_night():
		pending_noises.append(Vector4(origin.x, origin.y, origin.z, radius))


func blocks_market() -> bool:
	return entered >= 0 or active >= 0 or scout_at >= 0 or guard_warning


func _is_mosque(index: int) -> bool:
	return index == ENTRANCES.data.size()


func _job_index(marker: int) -> int:
	return marker - ENTRANCES.data.size() - 1


func _is_heist(index: int) -> bool:
	return _job_index(index) >= 0


func next_job() -> int:
	return Heists.next_job(inventory.claimed)


func _scout_key(job: int) -> String:
	return "scout:%d:%d" % [atmosphere.day_number, job]


func next_entrance_scouted() -> bool:
	return inventory.claimed.has(_scout_key(next_job()))


func _can_scout(index: int) -> bool:
	if index < 0 or index >= markers.size() or not atmosphere.is_mist() \
			or not player.ground_available or player.flying or player.tram_car >= 0:
		return false
	var job := _job_index(index)
	if job < 0 or job != next_job():
		return false
	var marker := markers[index]
	if marker.global_position.distance_squared_to(player.global_position) > SCOUT_REACH ** 2:
		return false
	if not grounded_heists.has(index) and not _ground_heist(index, marker):
		return false
	return _near_entrance(marker)


func _offer_scouting() -> void:
	var job := next_job()
	if job >= Heists.JOBS.size():
		return
	var index: int = ENTRANCES.data.size() + 1 + job
	if _can_scout(index):
		scout_at = index
		prompt = "Entrance scouted · Return after dark" if next_entrance_scouted() else "B  Scout entrance · Faster lock tonight"


func next_target() -> Dictionary:
	var index := next_job()
	if index >= Heists.JOBS.size():
		return {}
	var marker := markers[ENTRANCES.data.size()+1+index]
	return {"index":index, "name":Heists.JOBS[index][0],
		"point":Vector2(marker.position.x,marker.position.z)}


func _eligible(index: int) -> bool:
	if _is_heist(index):
		return atmosphere.is_night() and _job_index(index) >= next_job()
	if _is_mosque(index):
		return atmosphere.is_night()
	if not atmosphere.is_night() or posmod(index * 13 + int(atmosphere.day_number) * 7, 11) >= ACTIVE_HOUSE_PHASES:
		return false
	for cache in CACHE_COUNT:
		if not inventory.claimed.has(_loot_id(index, cache)):
			return true
	return false


func _update_street(down: bool, delta: float, pressed := false) -> void:
	if not atmosphere.is_night():
		active = -1
		held_time = 0.0
		prompt = ""
		if street_markers_active:
			_hide_markers()
		_offer_scouting()
		return

	street_markers_active = true
	_select_night_markets()
	var nearest := -1
	var preferred := -1
	var current_job := next_job()
	var distance := REACH * REACH
	var lit_marker: Node3D
	var light_distance := 15.0 * 15.0
	var walking: bool = player.ground_available and not player.flying and player.tram_car < 0
	for i in markers.size():
		var marker := markers[i]
		var squared := marker.global_position.distance_squared_to(player.global_position)
		var eligible := squared < 120.0 * 120.0 and (market_sites.has(i) or _eligible(i))
		if eligible and _is_heist(i) and not grounded_heists.has(i):
			eligible = _ground_heist(i, marker)
		var current_landmark := _is_heist(i) and _job_index(i) == current_job
		marker.visible = eligible and (not _is_heist(i) or current_landmark)
		if door_light_enabled and marker.visible and squared < light_distance:
			lit_marker = marker
			light_distance = squared
		if walking and eligible and squared < REACH * REACH and (current_landmark or squared < distance) and _near_entrance(marker):
			if current_landmark:
				preferred = i
			if squared < distance:
				nearest = i
				distance = squared
	if preferred >= 0:
		nearest = preferred
	door_light.visible = lit_marker != null
	if lit_marker != null:
		door_light.light_color = Color("#ff4938") if lit_marker.get_child(0).material_override == market_floor else Color("#ffbf4d")
		door_light.global_position = lit_marker.global_position + Vector3.UP * .34 - lit_marker.global_basis.z * .65
	if nearest != active or not down:
		held_time = 0.0
	active = nearest
	prompt = ""
	if active < 0:
		return
	if market_sites.has(active):
		prompt = "E  Trade at black market"
		return
	if _is_heist(active):
		var job := _job_index(active)
		var target := next_target()
		if job > next_job():
			prompt = "Locked · finish " + str(target.get("name","the previous landmark"))
		else:
			var duration := LANDMARK_HOLD_TIME + job * .12
			if next_entrance_scouted():
				duration *= SCOUT_LOCK_SCALE
			if _pick_lock(down, delta, duration, str(Heists.JOBS[job][0])):
				_begin_heist(active)
		return
	if _is_mosque(active):
		prompt = "E  Enter " + MOSQUE
		if pressed:
			_enter(active)
		return
	if _pick_lock(down, delta, HOLD_TIME, "house"):
		_enter(active)


func _pick_lock(down: bool, delta: float, duration: float, location: String) -> bool:
	if gear.item != Sprites.LOCKPICK:
		held_time = 0.0
		prompt = "Equip lockpick · " + location
		return false
	if inventory.items.has(Stock.PICKS):
		duration *= MarketUpgrades.QUICK_LOCK_SCALE
	prompt = "Hold P  Pick lock · " + location
	if not down:
		return false
	held_time += delta
	lock_progress = clampf(held_time / duration, 0.0, 1.0)
	prompt = "Picking lock  %d%%" % mini(99, roundi(lock_progress * 100.0))
	if held_time >= duration:
		_play_interaction(LOCK_CLICK, -13.0)
		return true
	return false


func play_jail_latch() -> void:
	_play_interaction(JAIL_LATCH, -13.0)


func _play_interaction(sound: AudioStream, volume: float) -> void:
	interaction_audio.stream = sound
	interaction_audio.volume_db = volume
	interaction_audio.play()


func _update_patrols(delta: float) -> void:
	guard_warning = false
	guard_chasing = false
	guard_investigating = false
	player_suspicion = 0.0
	if not atmosphere.is_night():
		if not guards.is_empty():
			_clear_guards()
		return
	patrol_refresh -= delta
	if patrol_refresh <= 0:
		patrol_refresh = .55
		_refresh_patrols()
	for guard in guards.values():
		if _check_guard(guard, delta):
			return


func _update_indoor_patrols(delta: float) -> void:
	guard_warning = false
	guard_chasing = false
	guard_investigating = false
	player_suspicion = 0.0
	var night: bool = atmosphere.is_night()
	for guard in indoor_guards:
		guard.visible = night and not guard.get_meta("combat_down", false)
		if night and _check_guard(guard, delta):
			return


func _check_guard(guard: LandmarkGuard, delta: float) -> bool:
	if guard.get_meta("combat_down", false):
		return false
	var can_catch: bool = player.ground_available and not player.flying and player.tram_car < 0
	guard.mist_cover = roundf(float(atmosphere.fog_amount) * 8.0) / 8.0 if entered < 0 else 0.0
	var sees := can_catch and guard.sees_player()
	if not sees:
		for noise in pending_noises:
			guard.consider_sound(Vector3(noise.x, noise.y, noise.z), noise.w)
	if sees:
		var visibility := 1.0
		if entered < 0 and is_instance_valid(street_lighting):
			visibility = guard.visibility_multiplier(street_lighting.player_in_lamplight)
		guard.suspicion = minf(1.0, guard.suspicion + delta * visibility / 1.15)
	else:
		guard.suspicion = maxf(0.0, guard.suspicion - delta * 2.6)
	player_suspicion = maxf(player_suspicion, guard.suspicion)
	guard.advance(delta, sees)
	guard_investigating = guard_investigating or guard.investigation_time > 0.0
	guard_warning = guard_warning or guard.suspicion > .16 or guard_investigating
	guard_chasing = guard_chasing or (sees and guard.suspicion > .18 and not guard.return_trail.is_empty())
	if not can_catch or not guard.touches_player():
		return false
	caught = true
	held_time = 0.0
	player.velocity = Vector3.ZERO
	caught_by_guard.emit(guard.patrol_location)
	return true


func _refresh_patrols() -> void:
	var street := Vector2(player.global_position.x,player.global_position.z)
	for job in Heists.JOBS.size():
		var index := ENTRANCES.data.size()+1+job
		var marker := markers[index]
		var point := Vector2(marker.global_position.x,marker.global_position.z)
		if not _needs_patrol(index, point.distance_squared_to(street), PATROL_RADIUS):
			continue
		if not grounded_heists.has(index) and not _ground_heist(index, marker):
			continue
		var route := LandmarkGuard.make_path(marker, player)
		_spawn_patrol(index, route, Heists.JOBS[job][0])
	var tram: Node = player.tram
	if not is_instance_valid(tram):
		return
	if patrol_stop_count != tram.stops.size():
		_build_street_patrols(tram)
	for patrol_index: int in street_patrols.size():
		var index := markers.size() + patrol_index
		var patrol: Dictionary = street_patrols[patrol_index]
		var center: Vector3 = patrol.center
		var point := Vector2(center.x, center.z)
		if not _needs_patrol(index, point.distance_squared_to(street), STREET_PATROL_RADIUS):
			continue
		var route := LandmarkGuard.make_street_path(center, patrol.tangent, player, patrol.along_tracks)
		_spawn_patrol(index, route, patrol.location)


func _build_street_patrols(tram: Node) -> void:
	for index in range(markers.size(), markers.size() + street_patrols.size()):
		if guards.has(index):
			guards[index].queue_free()
			guards.erase(index)
		failed_routes.erase(index)
	street_patrols.clear()
	patrol_stop_count = tram.stops.size()
	var public_points := PackedVector2Array()
	for stop: int in patrol_stop_count:
		var station: Dictionary = tram.stops[stop]
		var center: Vector3 = station.position
		public_points.append(Vector2(center.x, center.z))
		_add_street_patrol(tram, stop, 0.0, center, station.name, false)
	# Work outward between stops on the same public corridor. The returning
	# tram track samples the same streets, so suppress nearby duplicates.
	for stop: int in patrol_stop_count:
		var station: Dictionary = tram.stops[stop]
		var next: Dictionary = tram.stops[(stop + 1) % patrol_stop_count]
		var gap := fposmod(float(next.progress) - float(station.progress), tram.length)
		var segments := maxi(1, roundi(gap / STREET_PATROL_SPACING))
		for segment in range(1, segments):
			var offset := gap * segment / segments
			var center: Vector3 = tram.stop_view(stop, offset)
			var point := Vector2(center.x, center.z)
			var crowded := false
			for other in public_points:
				if point.distance_squared_to(other) < 86.0 ** 2:
					crowded = true
					break
			if crowded:
				continue
			public_points.append(point)
			_add_street_patrol(tram, stop, offset, center, station.name, true)


func _add_street_patrol(tram: Node, stop: int, offset: float, center: Vector3,
		location: String, along_tracks: bool) -> void:
	var tangent: Vector3 = tram.stop_view(stop, offset + 4.0) - tram.stop_view(stop, offset - 4.0)
	tangent.y = 0.0
	if not tangent.is_zero_approx():
		street_patrols.append({"center": center, "tangent": tangent.normalized(),
			"location": location, "along_tracks": along_tracks})


func _needs_patrol(index: int, distance: float, radius: float) -> bool:
	if distance > radius * radius:
		if guards.has(index):
			guards[index].queue_free()
			guards.erase(index)
		failed_routes.erase(index)
		return false
	return not guards.has(index) and Time.get_ticks_msec() >= failed_routes.get(index, 0)


func _spawn_patrol(index: int, route: PackedVector3Array, location: String) -> void:
	if route.is_empty():
		# The next streamed tile may not have collision on the first pass.
		failed_routes[index] = Time.get_ticks_msec() + PATROL_RETRY_MS
		return
	# Pick the far end so a patrol doesn't appear directly on top of the player.
	if index >= markers.size() and route[0].distance_squared_to(player.global_position) < route[-1].distance_squared_to(player.global_position):
		route.reverse()
	guards[index] = _make_guard(self, route, location)


func _make_guard(parent: Node3D, route: PackedVector3Array, location: String) -> LandmarkGuard:
	var guard := LandmarkGuard.new()
	guard.player = player
	guard.patrol_location = location
	guard.path = route
	var heading := route[1] - route[0]
	guard.facing = Vector3(heading.x, 0, heading.z).normalized()
	parent.add_child(guard)
	guard.global_position = route[0]
	return guard


func _clear_guards() -> void:
	for guard in guards.values():
		guard.queue_free()
	guards.clear()
	failed_routes.clear()
	patrol_refresh = 0.0


func reset_street_state() -> void:
	caught = false
	guard_warning = false
	guard_chasing = false
	guard_investigating = false
	player_suspicion = 0.0
	active = -1
	scout_at = -1
	scout_requested = false
	held_time = 0.0
	lock_progress = 0.0
	was_down = Input.is_physical_key_pressed(KEY_E)
	prompt = ""
	pending_noises.clear()
	_clear_guards()
	_hide_markers()


func _hide_markers() -> void:
	street_markers_active = false
	for marker in markers:
		marker.hide()
	door_light.hide()


func _near_entrance(marker: Node3D) -> bool:
	var from := player.global_position + Vector3.UP * 1.15
	var to := marker.global_position + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _ground_heist(index: int, marker: Node3D) -> bool:
	var site: Vector3 = marker.global_position
	var space := get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO,marker.global_basis.z*1.2,-marker.global_basis.z*1.2,
			marker.global_basis.x*1.5,-marker.global_basis.x*1.5]:
		var at := site+offset
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*2.8,at-Vector3.UP*3.4,3,[player.get_rid()])
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < .68 or (hit.collider.collision_layer & 10) != 0:
			continue
		var foot: Vector3 = hit.position+Vector3.UP*.13
		if not player._can_fit_at(foot):
			continue
		marker.global_position = foot
		grounded_heists[index] = true
		return true
	return false


func _begin_heist(index: int) -> void:
	if not atmosphere.is_night() or transitioning or caught or _job_index(index) != next_job():
		return
	transitioning = true
	pending_noises.clear()
	player.reset_stealth_motion()
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	transition.begin(Heists.JOBS[_job_index(index)][0])
	await get_tree().create_timer(.34).timeout
	_enter(index)
	await get_tree().create_timer(.62).timeout
	var fade := transition.create_tween()
	fade.tween_property(transition,"modulate:a",0.0,.18)
	await fade.finished
	transition.hide()
	was_down = Input.is_physical_key_pressed(KEY_E)
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)
	transitioning = false


func _enter(index: int) -> void:
	if not atmosphere.is_night() or (_is_heist(index) and _job_index(index) != next_job()):
		return
	entered = index
	active = -1
	held_time = 0.0
	prompt = ""
	exit_position = markers[index].global_position + markers[index].global_basis.z * .92 + Vector3.UP * .14
	if _is_heist(index) and not player._can_fit_at(exit_position):
		exit_position = markers[index].global_position + Vector3.UP*.06
	exit_yaw = player.rotation.y
	_hide_markers()
	pending_noises.clear()
	player.reset_stealth_motion()
	gear.set_indoor(true)
	room = Node3D.new()
	room.position = Vector3(exit_position.x, 900.0, exit_position.z)
	add_child(room)
	if _is_heist(index):
		var eyes := player.get_node("Eyes") as Camera3D
		previous_camera_environment = eyes.environment
		var interior := atmosphere.environment.duplicate() as Environment
		interior.fog_enabled = false
		interior.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		interior.ambient_light_color = Color("#d9dce1")
		interior.ambient_light_energy = .56
		eyes.environment = interior
		var details := HeistRooms.build(room, Heists.JOBS[_job_index(index)])
		props.append(details.prop)
		loot_points.append(details.reach)
		for local_route: PackedVector3Array in details.patrols:
			var route := PackedVector3Array()
			for point in local_route:
				route.append(room.to_global(point))
			indoor_guards.append(_make_guard(room, route, Heists.JOBS[_job_index(index)][0]))
	elif _is_mosque(index):
		_furnish_mosque()
	else:
		_furnish(index)
	player.position = room.position + Vector3(0, .08, 2.12)
	player.rotation.y = 0.0
	player.get_node("Eyes").rotation.x = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _leave() -> void:
	if _is_heist(entered):
		player.get_node("Eyes").environment = previous_camera_environment
		previous_camera_environment = null
	player.position = exit_position
	player.velocity = Vector3.ZERO
	player.rotation.y = exit_yaw
	player.reset_physics_interpolation()
	pending_noises.clear()
	player.reset_stealth_motion()
	gear.set_indoor(false)
	indoor_guards.clear()
	room.queue_free()
	room = null
	entered = -1
	loot_points.clear()
	props.clear()
	prompt = ""


func _update_inside(pressed: bool) -> void:
	var local := player.position - room.position
	prompt = ""
	if local.distance_squared_to(Vector3(0, .10, 2.77)) < 1.55 * 1.55:
		prompt = "E  Leave landmark" if _is_heist(entered) else ("E  Leave mosque" if _is_mosque(entered) else "E  Leave house")
		if pressed:
			_leave()
		return
	if not atmosphere.is_night():
		prompt = "Morning has come · leave through the door"
		return
	var closest := -1
	var reach := .80 if _is_mosque(entered) else 1.75
	var best := reach * reach
	for i in loot_points.size():
		var distance := loot_points[i].distance_squared_to(local)
		if distance < best and not inventory.claimed.has(_loot_id(entered, i)):
			if _is_heist(entered) and not _artifact_visible(props[i]):
				continue
			best = distance
			closest = i
	if closest < 0:
		return
	var item := _item_name(entered, closest)
	prompt = "E  Steal %s" % item
	if not pressed:
		return
	if inventory.collect(_loot_id(entered, closest), item, atmosphere.day_number):
		props[closest].hide()
		gear.message = "Took " + item
		if _is_heist(entered):
			var target := next_target()
			gear.message = "Next target · " + str(target.name) if not target.is_empty() else "All ten landmark heists complete"
	else:
		gear.message = "Could not save the loot"


func _artifact_visible(prop: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(
		player.global_position + Vector3.UP * 1.25, prop.global_position + Vector3.UP * .15,
		1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _item_name(index: int, cache: int) -> String:
	if _is_heist(index):
		return Heists.JOBS[_job_index(index)][1]
	return "Shoes" if _is_mosque(index) else ("Old silver coin" if cache == 1 else HouseLoot.entry(index, cache)[0])


func _loot_id(house: int, place: int) -> String:
	if _is_heist(house):
		return Heists.claim_id(_job_index(house))
	return "mosque:bascarsija:shoes:%d" % place if _is_mosque(house) else "%d:%d" % [house, place]


func _furnish_mosque() -> void:
	var stone := Art.paint("PaleMosqueStone")
	var wood := Art.paint("DarkWood")
	var trim := Art.paint("LedgeWood")
	var carpet := StandardMaterial3D.new()
	carpet.albedo_color = Color("#773b37")
	var stripe := StandardMaterial3D.new()
	stripe.albedo_color = Color("#c19b63")
	_box(Vector3(0,-.12,-2.1), Vector3(10.0,.24,11.1), stone, true)
	_box(Vector3(0,4.25,-2.1), Vector3(10.0,.20,11.1), wood, true)
	for side in [-1,1]:
		_box(Vector3(side*4.9,2.05,-2.1), Vector3(.22,4.1,11.1), stone, true)
		_box(Vector3(side*4.76,.48,-2.1), Vector3(.07,.96,10.9), trim)
		for z in [-6.2,-3.5,-.8]:
			_box(Vector3(side*4.76,2.38,z), Vector3(.10,1.60,.88), wood)
			_box(Vector3(side*4.69,2.38,z), Vector3(.05,1.43,.71), Art.paint("LanternGlass"))
			for mullion in [-.21,0.0,.21]:
				_box(Vector3(side*4.65,2.38,z+mullion), Vector3(.06,1.42,.032), trim)
	_box(Vector3(0,2.05,-7.55), Vector3(9.9,4.1,.24), stone, true)
	_box(Vector3(0,2.05,3.34), Vector3(9.9,4.1,.24), stone, true)
	_box(Vector3(0,1.13,3.18), Vector3(1.28,2.26,.11), wood)
	var niche := StandardMaterial3D.new()
	niche.albedo_color = Color("#685845")
	_box(Vector3(0,1.06,-7.38), Vector3(.95,1.97,.06), niche)
	for side in [-1,1]:
		_box(Vector3(side*.57,1.09,-7.26), Vector3(.18,2.10,.16), stone)
	for segment in 11:
		var angle := (segment + .5) * PI / 11.0
		var block := BoxMesh.new()
		block.size = Vector3(.18,.19,.17)
		block.material = stone
		var voussoir := _piece(room, block, Vector3(cos(angle)*.57,2.1+sin(angle)*.65,-7.26))
		voussoir.rotation.z = angle - PI * .5
		var inset := BoxMesh.new()
		inset.size = Vector3(.10,maxf(.02,sin(angle)*.57),.055)
		inset.material = niche
		_piece(room, inset, Vector3(cos(angle)*.49,2.04+sin(angle)*.285,-7.36))
	_box(Vector3(0,.055,-6.96), Vector3(1.23,.11,.49), stone)
	for row in 6:
		var z := -6.5 + row * 1.19
		_box(Vector3(0,.02,z), Vector3(8.4,.04,1.16), carpet)
		for x in [-4.02,4.02]:
			_box(Vector3(x,.043,z), Vector3(.06,.008,1.10), stripe)
		_box(Vector3(0,.043,z+.48), Vector3(8.10,.008,.036), stripe)
	for y in [.19,.65,1.12]:
		_box(Vector3(2.57,y,2.91), Vector3(2.84,.078,.60), trim)
	for x in [1.18,3.96]:
		_box(Vector3(x,.67,2.91), Vector3(.09,1.35,.60), wood, true)
	for i in 3:
		var x := 1.62 + i * .91
		var shelf := Vector3(x,.69,2.91)
		props.append(HouseLoot.build(room, shelf, ["Shoes", .42]))
		props[i].visible = not inventory.claimed.has(_loot_id(entered, i))
		loot_points.append(Vector3(x,.04,2.21))
	for z in [1.0,-2.3,-5.65]:
		_box(Vector3(0,3.41,z), Vector3(.024,1.48,.024), trim)
		_box(Vector3(0,2.62,z), Vector3(.37,.26,.37), Art.paint("LanternGlass"))
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0,2.47,z)
		lamp.light_color = Color("#ffd09a")
		lamp.light_energy = 1.22
		lamp.omni_range = 7.0
		room.add_child(lamp)


func _furnish(index: int) -> void:
	var wood := Art.paint("DarkWood")
	var walls := Art.paint("BayPlaster")
	var trim := Art.paint("LedgeWood")
	var rug := StandardMaterial3D.new()
	rug.albedo_color = Color("#723d31") if index % 2 == 0 else Color("#435459")
	_box(Vector3(0, -.10, 0), Vector3(6.4, .2, 6.7), wood, true)
	_box(Vector3(0, 2.78, 0), Vector3(6.4, .16, 6.7), wood, true)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 3.17, 1.36, 0), Vector3(.19, 2.72, 6.7), walls, true)
		_box(Vector3(0, 1.36, side * 3.25), Vector3(6.4, 2.72, .19), walls, true)
		_box(Vector3(side * 3.04, .12, 0), Vector3(.13, .24, 6.32), trim)
	_box(Vector3(0, 1.05, 3.13), Vector3(.94, 2.10, .08), wood)
	_box(Vector3(-.32, 1.0, 3.07), Vector3(.10, .10, .08), trim)
	_box(Vector3(0, .013, .17), Vector3(2.8, .023, 3.8), rug)
	_box(Vector3(0, .014, .17), Vector3(2.63, .025, 3.56), Art.paint("Awning"))

	var side := -1.0 if index % 2 == 0 else 1.0
	var table := Vector3(side * 2.05, .82, -.96)
	_box(table, Vector3(1.04, .12, 1.48), trim, true)
	for x in [-.39, .39]:
		for z in [-.59, .59]:
			_box(table + Vector3(x, -.41, z), Vector3(.13, .82, .13), wood, true)
	var chest := Vector3(-side * 2.1, .39, -2.45)
	_box(chest, Vector3(1.18, .78, .67), wood, true)
	_box(chest + Vector3(0, .39, 0), Vector3(1.25, .09, .72), trim)
	_box(Vector3(0, .30, -2.78), Vector3(2.2, .6, .72), wood, true)
	_box(Vector3(0, .67, -2.76), Vector3(2.17, .17, .65), Art.paint("Awning"))
	props.append(HouseLoot.build(room, table + Vector3.UP * .065, HouseLoot.entry(index, 0)))
	props.append(HouseLoot.build(room, chest + Vector3.UP * .455, ["Old silver coin", .18]))
	props.append(HouseLoot.build(room, Vector3(0, .755, -2.66), HouseLoot.entry(index, 2)))
	loot_points.append(Vector3(table.x - side * .61, .04, table.z))
	loot_points.append(Vector3(chest.x, .04, chest.z + .41))
	loot_points.append(Vector3(0, .04, -2.03))
	for i in props.size():
		props[i].visible = not inventory.claimed.has(_loot_id(index, i))

	_box(Vector3(0, 2.02, -.7), Vector3(.29, .18, .29), Art.paint("LanternGlass"))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.90, -.7)
	light.light_color = Color("#ffd9a7")
	light.light_energy = 1.52
	light.omni_range = 8.5
	room.add_child(light)


func _piece(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


func _box(at: Vector3, size: Vector3, material: Material, solid := false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var part := _piece(room, mesh, at)
	if solid:
		part.create_convex_collision()
