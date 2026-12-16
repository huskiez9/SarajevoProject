extends Node3D

signal arrested
signal killed

const Guard := preload("res://city/civic/landmark_guard.gd")
const Stock := preload("res://city/civic/black_market_stock.gd")
const PoliceWeapon := preload("res://city/civic/police_weapon.gd")
const View := preload("res://city/ui/weapon_view.gd")
const SHOTS := preload("res://city/audio/game_shots.wav")
const MAX_WANTED := 5
const MAX_HITS := 5
# Magazine capacity, range, shot interval, and reload duration are game balance values.
const SPECS := {
	"pistol": [8, 34.0, .35, 1.05],
	"shotgun": [3, 17.0, .78, 1.60],
	"rifle": [15, 59.0, .17, 1.35],
}

var player: CharacterBody3D
var houses: Node
var eyes: Camera3D
var view: Node3D
var kind := ""
var magazines := {}
var wanted := 0
var hits := 0
var blood := 0.0
var requested := false
var wants_reload := false
var reload_time := 0.0
var shot_delay := 0.0
var reinforcement_delay := 0.0
var hit_delay := 0.0
var indoors := false
var active := false
var resolved := false
var officers: Array[Guard] = []
var officer_weapons: Dictionary[Guard, PoliceWeapon] = {}
var audio := AudioStreamPlayer.new()


func _ready() -> void:
	eyes = player.get_node("Eyes") as Camera3D
	view = View.new()
	eyes.add_child(view)
	audio.stream = SHOTS
	audio.max_polyphony = 3
	add_child(audio)
	houses.inventory.changed.connect(_reconcile_magazines)


func equip(item: String) -> void:
	var next := Stock.weapon_kind(item)
	if next == kind:
		return
	kind = next
	reload_time = 0.0
	requested = false
	wants_reload = false
	if not kind.is_empty() and not magazines.has(kind):
		magazines[kind] = 0
	view.equip(kind)


func set_active(value: bool) -> void:
	active = value
	view.visible = value
	if not value:
		requested = false
		wants_reload = false


func _unhandled_input(event: InputEvent) -> void:
	if not active or kind.is_empty() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		wants_reload = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		requested = true
	else:
		return
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not active or resolved:
		return
	blood = maxf(0.0, blood - delta * .55)
	hit_delay = maxf(0.0, hit_delay - delta)
	shot_delay = maxf(0.0, shot_delay - delta)
	if not kind.is_empty():
		_update_weapon(delta)
	if wanted > 0:
		_update_officers(delta)


func _update_weapon(delta: float) -> void:
	if reload_time > 0.0:
		reload_time = maxf(0.0, reload_time - delta)
		if reload_time == 0.0:
			magazines[kind] = mini(SPECS[kind][0], _ammo_count())
		requested = false
		wants_reload = false
		return
	if wants_reload or (requested and magazines[kind] == 0):
		if magazines[kind] < mini(SPECS[kind][0], _ammo_count()):
			reload_time = SPECS[kind][3]
			view.reload(reload_time)
	elif shot_delay <= 0.0 and (requested or (kind == "rifle" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))) and magazines[kind] > 0:
		_fire()
	requested = false
	wants_reload = false


func _ammo_count() -> int:
	return int(houses.inventory.items.get(Stock.AMMO[kind], 0))


func _reconcile_magazines() -> void:
	for item: String in Stock.WEAPONS:
		var weapon: String = Stock.WEAPONS[item]
		if not magazines.has(weapon):
			continue
		if houses.inventory.items.has(item):
			magazines[weapon] = mini(magazines[weapon], houses.inventory.items.get(Stock.AMMO[weapon], 0))
		else:
			magazines[weapon] = 0


func _fire() -> void:
	var weapon := kind
	var loaded := int(magazines.get(weapon, 0))
	if weapon.is_empty() or loaded <= 0:
		return
	if not houses.inventory.consume_round(Stock.AMMO[weapon]):
		return
	magazines[weapon] = mini(loaded - 1, houses.inventory.items.get(Stock.AMMO[weapon], 0))
	shot_delay = SPECS[weapon][2]
	view.fire()
	_play_shot(.84 if weapon == "shotgun" else (1.19 if weapon == "pistol" else 1.0), -14.0)
	player.noise_emitted.emit(player.global_position, 34.0)
	var start := eyes.global_position
	var direction := -eyes.global_basis.z
	var reach: float = SPECS[weapon][1]
	var wall := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(start, start + direction * reach, 5, [player.get_rid()]))
	var closest := reach if wall.is_empty() else start.distance_to(wall.position)
	var target: Node3D
	for actor: Node3D in get_tree().get_nodes_in_group("combat_actor"):
		if actor.is_queued_for_deletion() or not actor.is_visible_in_tree() or actor.get_meta("combat_down", false):
			continue
		var center := actor.global_position + Vector3.UP * float(actor.get_meta("combat_height", .90))
		var offset := center - start
		var depth := direction.dot(offset)
		if depth <= 0.0 or depth >= closest:
			continue
		var miss := offset - direction * depth
		var radius := Vector3(.36, .76, .36)
		if weapon == "shotgun":
			radius += Vector3.ONE * minf(.24, depth * .016)
		if (miss / radius).length_squared() < 1.0:
			target = actor
			closest = depth
	if target == null:
		return
	var health := int(target.get_meta("combat_health", 1)) - (2 if weapon == "shotgun" else 1)
	target.set_meta("combat_health", health)
	if health <= 0:
		target.set_meta("combat_down", true)
		target.hide()
		record_elimination()


func record_elimination() -> void:
	wanted = mini(MAX_WANTED, wanted + 1)
	reinforcement_delay = minf(reinforcement_delay, .70)


func _play_shot(pitch: float, volume: float) -> void:
	audio.pitch_scale = pitch
	audio.volume_db = volume
	audio.play()


func _update_officers(delta: float) -> void:
	if houses.entered >= 0:
		if not indoors:
			indoors = true
			for officer: Guard in officers:
				officer.hide()
		return
	if indoors:
		indoors = false
		for officer: Guard in officers:
			officer.set_meta("shot_cooldown", maxf(.75, float(officer.get_meta("shot_cooldown", 0.0))))
	for index in range(officers.size() - 1, -1, -1):
		var officer := officers[index]
		if officer.get_meta("combat_down", false) or officer.global_position.distance_squared_to(player.global_position) > 58.0 ** 2:
			officers.remove_at(index)
			officer_weapons.erase(officer)
			officer.queue_free()
			continue
		officer.show()
		var at := officer.global_position
		var target := player.global_position
		var distance := at.distance_to(target)
		var weapon := officer_weapons[officer]
		weapon.aim(target + Vector3.UP * .1 - at)
		if officer.touches_player():
			resolved = true
			arrested.emit()
			return
		var cooldown := maxf(0.0, float(officer.get_meta("shot_cooldown", 0.0)) - delta)
		var exempt: Array[RID] = [player.get_rid()]
		var clear := distance < 19.0 and get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.50, target + Vector3.UP * 1.12, 5, exempt)).is_empty()
		if clear and cooldown == 0.0 and hit_delay == 0.0:
			cooldown = randf_range(1.45, 2.2)
			weapon.flash()
			_play_shot(.91, -23.0)
			_take_hit()
			if resolved:
				return
		officer.set_meta("shot_cooldown", cooldown)
		var walking := false
		if not clear or distance > 10.0 or distance < 3.0:
			walking = officer._move_off_route(target, 3.2 + float(wanted) * .12, delta, .25)
		elif distance > .01:
			var facing := target - at
			facing.y = 0.0
			officer.facing = officer.facing.lerp(facing.normalized(), minf(1.0, delta * 7.0)).normalized()
		officer.return_trail.clear()
		officer._animate(delta, walking)
	reinforcement_delay -= delta
	if reinforcement_delay <= 0.0 and officers.size() < wanted:
		reinforcement_delay = maxf(1.35, 3.0 - wanted * .28)
		_spawn_officer()


func _spawn_officer() -> void:
	var heading := player.global_basis.z
	heading.y = 0.0
	heading = heading.normalized()
	for index in 6:
		var bearing := heading.rotated(Vector3.UP, float(index) * TAU / 6.0)
		var turn := Vector3.UP.cross(bearing)
		var at := player.global_position + bearing * (21.0 + officers.size() * 2.0)
		var space := get_world_3d().direct_space_state
		var route := Guard._sample_route(space, at, turn, 3.5, 5, player.get_rid())
		if not Guard._fits_route(route, player):
			continue
		var officer := Guard.new()
		officer.player = player
		officer.path = route
		officer.facing = -bearing
		officer.patrol_location = "Milicija"
		add_child(officer)
		officer.global_position = route[0]
		officer.sprite.modulate = Color("#8298bb")
		officer.flashlight.hide()
		officer.set_meta("shot_cooldown", 1.25)
		var weapon := PoliceWeapon.new()
		officer.add_child(weapon)
		weapon.aim(-bearing)
		officer_weapons[officer] = weapon
		officers.append(officer)
		return


func _take_hit() -> void:
	if resolved:
		return
	hits += 1
	hit_delay = .55
	blood = .93
	if hits >= MAX_HITS:
		resolved = true
		killed.emit()


func reset() -> void:
	indoors = false
	wanted = 0
	hits = 0
	blood = 0.0
	hit_delay = 0.0
	reinforcement_delay = 0.0
	reload_time = 0.0
	shot_delay = 0.0
	requested = false
	wants_reload = false
	if not kind.is_empty():
		view.equip("")
		view.equip(kind)
	resolved = false
	for officer: Guard in officers:
		officer.hide()
		officer.queue_free()
	officers.clear()
	officer_weapons.clear()


func prompt() -> String:
	if kind.is_empty():
		return ""
	if reload_time > 0.0:
		return "Reloading"
	var total := _ammo_count()
	var loaded := mini(magazines[kind], total)
	if total <= 0:
		return "No ammunition"
	return "R  Reload · %d reserve" % total if loaded == 0 else "%d loaded · %d reserve" % [loaded, total - loaded]
