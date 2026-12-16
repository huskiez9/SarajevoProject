extends Node3D

const ART := preload("res://city/civic/landmark_guard.png")
const SPEED := 1.45
const FIRST_PAUSE := 1.2
const TURN_PAUSE := .93
const SIGHT := 8.8
const SNEAK_SIGHT := 4.4
const SIGHT_DOT := .63
const BEAM_SLICES := 16
const BEAM_BANDS := 4
const CHASE_SPEED := 5.1
const CHASE_LEASH := 14.0
const INVESTIGATION_SPEED := 2.4
const INVESTIGATION_LIMIT := 5.0
const SEARCH_TIME := 1.5
const CONTACT_SIZE := Vector3(.54, 1.74, .44)
const BUILDING_LAYER := 8

var player: CharacterBody3D
var patrol_location := ""
var contact_box := BoxShape3D.new()
var sprite := Sprite3D.new()
var path := PackedVector3Array()
var step := 1
var direction := 1
var pause := FIRST_PAUSE
var suspicion := 0.0
var mist_cover := 0.0
var investigation_target := Vector3.ZERO
var investigation_time := 0.0
var investigation_power := 0.0
var search_heading := Vector3.ZERO
var clock := 0.0
var facing := Vector3.FORWARD
var return_trail := PackedVector3Array()
var flashlight := SpotLight3D.new()
var beam := ImmediateMesh.new()
var beam_material := StandardMaterial3D.new()
var beam_refresh := 0.0
var beam_reach := 0.0
var beam_origin := Vector3.INF
var beam_heading := Vector3.ZERO
var beam_idle := 0.0


func _ready() -> void:
	add_to_group("combat_actor")
	set_meta("combat_health", 2)
	contact_box.size = CONTACT_SIZE
	sprite.texture = ART
	sprite.hframes = 4
	sprite.vframes = 3
	sprite.pixel_size = .008
	sprite.position.y = .96
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	sprite.modulate = Color("#e0ded6")
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	add_child(sprite)
	flashlight.spot_angle = rad_to_deg(acos(SIGHT_DOT))
	flashlight.spot_attenuation = .85
	flashlight.light_color = Color("#ffe1a9")
	flashlight.light_energy = .9
	flashlight.shadow_enabled = true
	flashlight.position.y = 1.62
	add_child(flashlight)
	var footprint := MeshInstance3D.new()
	footprint.mesh = beam
	footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_material.vertex_color_use_as_albedo = true
	add_child(footprint)


func patrol(delta: float) -> void:
	var walking := false
	if pause > 0.0:
		pause = maxf(0.0,pause-delta)
	else:
		var goal := path[step]
		var movement := goal-global_position
		if movement.length_squared() < .006:
			if step+direction < 0 or step+direction >= path.size():
				direction *= -1
				pause = TURN_PAUSE
			step += direction
		else:
			facing = Vector3(movement.x,0,movement.z).normalized()
			global_position = global_position.move_toward(goal,SPEED*delta)
			walking = true
	_animate(delta, walking)


func _animate(delta: float, walking: bool) -> void:
	if walking:
		clock += delta
	var relative := player.global_position-global_position
	relative.y = 0
	var view := relative.normalized()
	var face := facing.dot(view)
	var row := 1 if face > .61 else (2 if face < -.61 else 0)
	sprite.frame = row*4 + (int(clock*7.8)%4 if walking else 1)
	sprite.flip_h = row == 0 and facing.cross(view).y > 0


func advance(delta: float, sees: bool) -> void:
	if sees:
		investigation_time = 0.0
		investigation_power = 0.0
		search_heading = Vector3.ZERO
		# Give the player a short warning before leaving the patrol route.
		var moved := false
		if suspicion > .18:
			moved = _pursue(delta)
		_animate(delta, moved)
	elif investigation_time > 0.0:
		_animate(delta, _investigate(delta))
	elif not return_trail.is_empty():
		# Retrace verified ground so a retreat never cuts through walls or across drops.
		var travel := SPEED * delta
		while travel > 0.0 and not return_trail.is_empty():
			var target := return_trail[-1]
			var movement := target - global_position
			var distance := movement.length()
			if movement.length_squared() > .000001:
				facing = Vector3(movement.x, 0, movement.z).normalized()
			global_position = global_position.move_toward(target, travel)
			travel -= distance
			if travel >= 0.0:
				return_trail.remove_at(return_trail.size() - 1)
		_animate(delta, true)
	else:
		patrol(delta)
	_update_flashlight(delta)


func consider_sound(origin: Vector3, radius: float) -> bool:
	var offset := origin - global_position
	var distance := offset.length()
	if distance >= radius or absf(offset.y) > 3.0:
		return false
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = [player.get_rid()]
	var carry := 1.0
	for height: float in [.43, 1.15]:
		var ear := global_position + Vector3.UP * 1.53
		var source := origin + Vector3.UP * height
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(ear, source, 1, excluded)).is_empty():
			carry -= .5
	var strength := radius * carry - distance
	if strength <= 0.0 or (investigation_time > 0.0 and strength + .8 < investigation_power):
		return false
	investigation_target = origin
	investigation_time = INVESTIGATION_LIMIT
	investigation_power = strength
	search_heading = Vector3.ZERO
	return true


func _investigate(delta: float) -> bool:
	investigation_time = maxf(0.0, investigation_time - delta)
	investigation_power = move_toward(investigation_power, 0.0, delta * 1.8)
	if not search_heading.is_zero_approx():
		var angle := sin((1.0 - investigation_time / SEARCH_TIME) * TAU) * .55
		facing = search_heading.rotated(Vector3.UP, angle)
		return false
	if _move_off_route(investigation_target, INVESTIGATION_SPEED, delta, .48):
		return true
	search_heading = facing
	investigation_time = minf(investigation_time, SEARCH_TIME)
	return false


func _pursue(delta: float) -> bool:
	return _move_off_route(player.global_position, CHASE_SPEED, delta, .04)


func _move_off_route(target: Vector3, speed: float, delta: float, stop_distance: float) -> bool:
	var offset := target - global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance <= stop_distance + .002:
		return false
	facing = offset / distance
	var next := global_position + facing * minf(distance - stop_distance, speed * delta)
	if not return_trail.is_empty() and next.distance_to(return_trail[0]) > CHASE_LEASH:
		return false
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = [player.get_rid()]
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		next + Vector3.UP * .55, next - Vector3.UP * .68, 3, excluded))
	if ground.is_empty() or ground.normal.y < .68 or (ground.collider.collision_layer & 10) != 0:
		return false
	next.y = ground.position.y + .035
	var obstacle := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * .7, next + Vector3.UP * .7 + facing * .26, 1, excluded)
	if not space.intersect_ray(obstacle).is_empty():
		return false
	return_trail.append(global_position)
	global_position = next
	return true


func _sight_range() -> float:
	var clear_range := SNEAK_SIGHT if player.sneaking else SIGHT
	# Use the same stepped reach for detection and the visible flashlight footprint.
	return clear_range * (1.0 - mist_cover * .28)


func _update_flashlight(delta: float) -> void:
	flashlight.look_at(flashlight.global_position + facing + Vector3.DOWN * .27)
	var reach := _sight_range()
	var origin := flashlight.global_position
	var reach_changed := not is_equal_approx(beam_reach, reach)
	if reach_changed:
		flashlight.spot_range = reach
	beam_refresh -= delta
	beam_idle -= delta
	var moved := beam_origin.distance_squared_to(origin) > .10 * .10
	var turned := beam_heading.dot(facing) < .998
	if not reach_changed and (beam_refresh > 0.0 or (not moved and not turned and beam_idle > 0.0)):
		return
	beam_refresh = .085
	beam_idle = .35
	beam_reach = reach
	beam_origin = origin
	beam_heading = facing
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = [player.get_rid()]
	var aim_height := .97 if player.sneaking else 1.53
	var half_angle := acos(SIGHT_DOT)
	var samples := PackedVector3Array()
	for slice in BEAM_SLICES + 1:
		var heading := facing.rotated(Vector3.UP, lerpf(-half_angle, half_angle, float(slice) / BEAM_SLICES))
		var end := global_position + heading * reach + Vector3.UP * aim_height
		var obstacle := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, end, 1, excluded))
		var length := reach
		if not obstacle.is_empty():
			length = maxf(.0, heading.dot(obstacle.position - origin) - .06)
		for band in BEAM_BANDS + 1:
			var at := global_position + heading * maxf(.05, length * float(band) / BEAM_BANDS)
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				at + Vector3.UP * 1.7, at - Vector3.UP * 3.0, 1, excluded))
			if not ground.is_empty():
				at.y = ground.position.y
			samples.append(to_local(at + Vector3.UP * .045))
	beam.clear_surfaces()
	beam.surface_begin(Mesh.PRIMITIVE_TRIANGLES, beam_material)
	for slice in BEAM_SLICES:
		for band in BEAM_BANDS:
			var left := slice * (BEAM_BANDS + 1) + band
			var right := left + BEAM_BANDS + 1
			for vertex: int in [left, right, right + 1, left, right + 1, left + 1]:
				var column := vertex / (BEAM_BANDS + 1)
				var rim := column == 0 or column == BEAM_SLICES or vertex % (BEAM_BANDS + 1) == BEAM_BANDS
				var core := absf(float(column) / BEAM_SLICES - .5) <= .25
				beam.surface_set_color(Color(.98, .70, .32, .42 if rim else (.29 if core else .12)))
				beam.surface_add_vertex(samples[vertex])
	beam.surface_end()


func sees_player() -> bool:
	var eyes := global_position+Vector3.UP*1.62
	var target := player.global_position+Vector3.UP*(.97 if player.sneaking else 1.53)
	var offset := target-eyes
	var distance := offset.length()
	var reach := _sight_range()
	if distance > reach or absf(offset.y) > 2.65:
		return false
	var plane := Vector3(offset.x,0,offset.z)
	if not plane.is_zero_approx() and facing.dot(plane.normalized()) < SIGHT_DOT:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eyes,target,1,[player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func visibility_multiplier(in_lamplight: bool) -> float:
	var offset := player.global_position - global_position
	var horizontal := Vector3(offset.x, 0.0, offset.z)
	if offset.length_squared() < 2.5 ** 2 or facing.dot(horizontal.normalized()) >= .90:
		return 1.0
	return 1.35 if in_lamplight else .40


func touches_player() -> bool:
	var offset := player.global_position - global_position
	if absf(offset.y) > 1.9 or Vector2(offset.x, offset.z).length_squared() > 1.0:
		return false
	var space := get_world_3d().direct_space_state
	var basis := Basis.looking_at(facing)
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = contact_box
	shape_query.transform = Transform3D(basis, global_position + Vector3.UP * CONTACT_SIZE.y * .5)
	shape_query.collision_mask = player.collision_layer
	for hit in space.intersect_shape(shape_query, 16):
		if hit.rid == player.get_rid():
			var body_height := Vector3.UP * .85
			var ray := PhysicsRayQueryParameters3D.create(
				global_position + body_height, player.global_position + body_height, 1, [player.get_rid()])
			return space.intersect_ray(ray).is_empty()
	return false


static func make_path(marker: Node3D, player_body: CharacterBody3D) -> PackedVector3Array:
	var space := marker.get_world_3d().direct_space_state
	var entrance := marker.global_position
	for distance: float in [2.8, 4.8, 1.65, 7.5]:
		for turn: int in [0, 1, -1, 2, -2, 3, -3, 4]:
			var angle := turn * TAU / 8
			var axis := marker.global_basis.x.rotated(Vector3.UP, angle)
			var outward := marker.global_basis.z.rotated(Vector3.UP, angle)
			var center := entrance + outward * distance
			# A clear patrol on its own can still be on the far side of a wall.
			var approach := _sample_route(space, entrance.lerp(center, .5), outward,
				distance * .5, 7, player_body.get_rid())
			if not _fits_route(approach, player_body, false):
				continue
			for width: float in [4.8, 3.5, 2.25]:
				var route := _sample_route(space, center, axis, width, 7, player_body.get_rid())
				if _fits_route(route, player_body):
					return route
	return PackedVector3Array()


static func _fits_route(route: PackedVector3Array, player_body: CharacterBody3D, outdoor := true) -> bool:
	if route.is_empty():
		return false
	for index in route.size():
		if not _fits_patrol_point(route[index], player_body, outdoor):
			return false
		if index > 0 and outdoor and not _open_sky(route[index - 1].lerp(route[index], .5), player_body):
			return false
	return true


static func _fits_patrol_point(point: Vector3, player_body: CharacterBody3D, outdoor: bool) -> bool:
	if not player_body._can_fit_at(point + Vector3.UP * .09):
		return false
	return not outdoor or _open_sky(point, player_body)


static func _open_sky(point: Vector3, player_body: CharacterBody3D) -> bool:
	# Baked terrain continues through building shells, so a good floor hit alone
	# does not tell us whether a patrol point is in a street or inside a house.
	var up := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .08,
		point + Vector3.UP * 200.0, BUILDING_LAYER, [player_body.get_rid()])
	up.hit_back_faces = true
	up.hit_from_inside = true
	return player_body.get_world_3d().direct_space_state.intersect_ray(up).is_empty()


static func make_street_path(center: Vector3, tangent: Vector3, player_body: CharacterBody3D,
		along_tracks := false) -> PackedVector3Array:
	var space := player_body.get_world_3d().direct_space_state
	var side := tangent.cross(Vector3.UP)
	var offsets := [2.5, -2.5, 5.0, -5.0, 0.0]
	if along_tracks:
		# Offsets are from the center of the tram line for the added street routes.
		offsets = [8.5, -8.5, 6.5, -6.5, 11.0, -11.0, 4.5, -4.5]
	for half_length: float in [20.0, 13.0, 7.5]:
		for side_offset: float in offsets:
			for angle: float in [0.0, .20, -.20]:
				var route := _sample_route(space, center + side * side_offset,
					tangent.rotated(Vector3.UP, angle), half_length, 13, player_body.get_rid())
				if _fits_route(route, player_body):
					return route
	return PackedVector3Array()


static func _sample_route(space: PhysicsDirectSpaceState3D, center: Vector3, axis: Vector3,
		half_length: float, point_count: int, player_rid: RID) -> PackedVector3Array:
	var route := PackedVector3Array()
	for i in point_count:
		var at := center + axis * lerpf(-half_length, half_length, float(i) / (point_count - 1))
		var ground_ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.45, at - Vector3.UP * 2.2,
			3, [player_rid])
		var hit := space.intersect_ray(ground_ray)
		if hit.is_empty() or hit.normal.y < .68 or (hit.collider.collision_layer & 10) != 0:
			return PackedVector3Array()
		var point: Vector3 = hit.position + Vector3.UP * .035
		if not route.is_empty():
			if absf(route[-1].y - point.y) > .68:
				return PackedVector3Array()
			for height in [.34, 1.03]:
				var clearance := Vector3.UP * float(height)
				var ray := PhysicsRayQueryParameters3D.create(route[-1] + clearance,
					point + clearance, 1, [player_rid])
				ray.hit_from_inside = true
				if not space.intersect_ray(ray).is_empty():
					return PackedVector3Array()
		route.append(point)
	return route
