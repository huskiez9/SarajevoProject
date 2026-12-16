extends Node3D

signal robbed

const Clubs := preload("res://city/civic/clubs.gd")
const Guard := preload("res://city/civic/landmark_guard.gd")

var player: CharacterBody3D
var thief: Guard
var tag: Label3D
var chase_left := 0.0
var last_seen := Vector3.ZERO
var was_chasing := false
var district := ""
var retry := 0.0
var active := false
var resolving := false


func _physics_process(delta: float) -> void:
	if not active or resolving:
		return
	var at := player.global_position
	var current := Clubs.district_at(Vector2(at.x, at.z))
	if current != district:
		clear()
		district = current
		retry = 1.5
	if current.is_empty():
		return
	if is_instance_valid(thief):
		if thief.get_meta("combat_down", false) or thief.global_position.distance_squared_to(at) > 44.0 ** 2:
			clear()
			retry = 9.0
			return
		_update_thief(at, delta)
		return
	retry -= delta
	if retry <= 0.0:
		retry = 2.5
		_spawn(at)


func _update_thief(at: Vector3, delta: float) -> void:
	var distance := thief.global_position.distance_squared_to(at)
	tag.visible = distance < 13.0 ** 2
	var on_foot: bool = not player.flying and player.tram_car < 0
	if on_foot and thief.touches_player():
		resolving = true
		robbed.emit()
		return
	chase_left = maxf(0.0, chase_left - delta)
	if on_foot and distance < (8.0 if player.sneaking else 13.0) ** 2:
		var sight := PhysicsRayQueryParameters3D.create(thief.global_position + Vector3.UP * 1.35,
			at + Vector3.UP * .90, 5, [player.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			chase_left = 1.25
			last_seen = at
	if chase_left > 0.0:
		var movement := thief._move_off_route(last_seen, 3.8, delta, .16)
		thief.return_trail.clear()
		thief._animate(delta, movement)
		was_chasing = true
	elif was_chasing:
		var start := thief.path[0]
		if thief.global_position.distance_squared_to(start) < .45 ** 2:
			was_chasing = false
		else:
			var walking := thief._move_off_route(start, 2.2, delta, .35)
			thief.return_trail.clear()
			thief._animate(delta, walking)
			if not walking and distance > 22.0 ** 2:
				clear()
				retry = 5.0
	else:
		thief.patrol(delta)


func _spawn(at: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var seed := float(Time.get_ticks_msec() % 628) * .01
	for index in 8:
		var bearing := Vector3.FORWARD.rotated(Vector3.UP, seed + index * TAU / 8.0)
		var candidate := at + bearing * 16.0
		var route := Guard._sample_route(space, candidate, bearing.cross(Vector3.UP), 2.0, 3, player.get_rid())
		if not Guard._fits_route(route, player):
			continue
		var point := route[0]
		if Clubs.district_at(Vector2(point.x, point.z)) != district:
			continue
		thief = Guard.new()
		thief.player = player
		thief.path = route
		thief.facing = -bearing
		add_child(thief)
		thief.global_position = point
		thief.flashlight.hide()
		thief.sprite.modulate = Color("#8f7660")
		thief.set_meta("combat_health", 1)
		tag = Label3D.new()
		tag.text = "THIEF"
		tag.font = preload("res://city/civic/street_font.tres")
		tag.font_size = 22
		tag.pixel_size = .0045
		tag.modulate = Color("#d2a482")
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 1.92
		thief.add_child(tag)
		tag.hide()
		return


func clear() -> void:
	if is_instance_valid(thief):
		thief.hide()
		thief.queue_free()
	thief = null
	tag = null
	chase_left = 0.0
	was_chasing = false
