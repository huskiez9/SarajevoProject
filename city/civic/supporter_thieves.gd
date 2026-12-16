extends Node3D

signal robbed

const Clubs := preload("res://city/civic/clubs.gd")
const Guard := preload("res://city/civic/landmark_guard.gd")

var player: CharacterBody3D
var thief: Guard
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
	if current.is_empty():
		return
	if is_instance_valid(thief):
		if thief.get_meta("combat_down", false) or thief.global_position.distance_squared_to(at) > 44.0 ** 2:
			clear()
			retry = 9.0
			return
		if not player.flying and player.tram_car < 0 and thief.touches_player():
			resolving = true
			robbed.emit()
			return
		var movement := thief._move_off_route(at, 3.8, delta, .16)
		thief.return_trail.clear()
		thief._animate(delta, movement)
		return
	retry -= delta
	if retry <= 0.0:
		retry = 2.5
		_spawn(at)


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
		var tag := Label3D.new()
		tag.text = "THIEF"
		tag.font_size = 22
		tag.pixel_size = .0045
		tag.modulate = Color("#d2a482")
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = 1.92
		thief.add_child(tag)
		return


func clear() -> void:
	if is_instance_valid(thief):
		thief.hide()
		thief.queue_free()
	thief = null
