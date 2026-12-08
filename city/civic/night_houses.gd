extends Node3D

const Art := preload("res://city/art.gd")
const Inventory := preload("res://city/ui/inventory.gd")
const Gear := preload("res://city/player_gear.gd")
const Sprites := preload("res://city/ui/tool_sprites.gd")
const ENTRANCES := preload("res://city/civic/house_entries.json")
const HouseLoot := preload("res://city/civic/house_loot.gd")
const ItemSprites := preload("res://city/ui/item_sprites.gd")
const CACHE_COUNT := 3
const HOLD_TIME := 1.1
const REACH := 2.35
const MOSQUE := "Baščaršijska džamija"
const MOSQUE_ENTRANCE := [149.0, 49.52, -116.6, PI]

var player: CharacterBody3D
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
var was_down := false
var door_light: OmniLight3D
var door_light_enabled := true
var street_markers_active := false


func _ready() -> void:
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
	for row: Array in ENTRANCES.data + [MOSQUE_ENTRANCE]:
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


func set_door_light_enabled(value: bool) -> void:
	door_light_enabled = value
	if not value:
		door_light.hide()


func lootable_positions(center: Vector2, radius: float, limit := -1) -> PackedVector2Array:
	var points := PackedVector2Array()
	if not atmosphere.is_night():
		return points
	var nearby: Array[Array] = []
	for index in markers.size():
		var at := markers[index].global_position
		var point := Vector2(at.x, at.z)
		var distance := point.distance_squared_to(center)
		if distance <= radius * radius and _eligible(index):
			nearby.append([distance, point])
	nearby.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for index in (nearby.size() if limit < 0 else mini(limit, nearby.size())):
		points.append(nearby[index][1])
	return points


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	var down := Input.is_physical_key_pressed(KEY_E)
	var pressed := down and not was_down
	was_down = down
	if entered >= 0:
		_update_inside(pressed)
	else:
		_update_street(down, delta, pressed)


func blocks_market() -> bool:
	return entered >= 0 or active >= 0


func _is_mosque(index: int) -> bool:
	return index == ENTRANCES.data.size()


func _eligible(index: int) -> bool:
	if _is_mosque(index):
		return atmosphere.is_night()
	if not atmosphere.is_night() or posmod(index * 13 + int(atmosphere.day_number) * 7, 11) >= 4:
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
		return

	street_markers_active = true
	var nearest := -1
	var distance := REACH * REACH
	var lit_marker: Node3D
	var light_distance := 15.0 * 15.0
	var walking: bool = player.ground_available and not player.flying and player.tram_car < 0
	for i in markers.size():
		var marker := markers[i]
		var squared := marker.global_position.distance_squared_to(player.global_position)
		var eligible := squared < 120.0 * 120.0 and _eligible(i)
		marker.visible = eligible
		if door_light_enabled and eligible and squared < light_distance:
			lit_marker = marker
			light_distance = squared
		if walking and eligible and squared < distance and _near_entrance(marker):
			nearest = i
			distance = squared
	door_light.visible = lit_marker != null
	if lit_marker != null:
		door_light.global_position = lit_marker.global_position + Vector3.UP * .34 - lit_marker.global_basis.z * .65
	if nearest != active or not down:
		held_time = 0.0
	active = nearest
	prompt = ""
	if active < 0:
		return
	if _is_mosque(active):
		prompt = "E  Enter " + MOSQUE
		if pressed:
			_enter(active)
		return
	if gear.item != Sprites.LOCKPICK:
		held_time = 0.0
		prompt = "Equip your lockpick to enter"
		return
	prompt = "Hold E  Pick the lock"
	if down:
		held_time += delta
		prompt = "Picking lock  %d%%" % mini(99, roundi(held_time / HOLD_TIME * 100.0))
		if held_time >= HOLD_TIME:
			_enter(active)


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


func _enter(index: int) -> void:
	entered = index
	active = -1
	held_time = 0.0
	prompt = ""
	exit_position = markers[index].global_position + markers[index].global_basis.z * .92 + Vector3.UP * .14
	exit_yaw = player.rotation.y
	_hide_markers()
	gear.set_indoor(true)
	room = Node3D.new()
	room.position = Vector3(exit_position.x, 900.0, exit_position.z)
	add_child(room)
	if _is_mosque(index):
		_furnish_mosque()
	else:
		_furnish(index)
	player.position = room.position + Vector3(0, .08, 2.12)
	player.rotation.y = 0.0
	player.get_node("Eyes").rotation.x = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _leave() -> void:
	player.position = exit_position
	player.velocity = Vector3.ZERO
	player.rotation.y = exit_yaw
	player.reset_physics_interpolation()
	gear.set_indoor(false)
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
		prompt = "E  Leave mosque" if _is_mosque(entered) else "E  Leave house"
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
			best = distance
			closest = i
	if closest < 0:
		return
	var item := _item_name(entered, closest)
	var money := 5 + posmod(entered * 7, 15) if closest == 1 and not _is_mosque(entered) else 0
	var label := item if money == 0 else "%d KM" % money
	prompt = ("E  Steal %s" if _is_mosque(entered) else "E  Take %s") % label
	if not pressed:
		return
	if inventory.collect(_loot_id(entered, closest), item, money):
		props[closest].hide()
		gear.message = "Took " + label
	else:
		gear.message = "Could not save the loot"


func _item_name(index: int, cache: int) -> String:
	return "Shoes" if _is_mosque(index) else ("" if cache == 1 else HouseLoot.entry(index, cache)[0])


func _loot_id(house: int, place: int) -> String:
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
	props.append(HouseLoot.build(room, chest + Vector3.UP * .455, [ItemSprites.WALLET_CASH, .25]))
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
