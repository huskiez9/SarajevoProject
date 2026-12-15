extends Node3D

const RECEIPT := preload("res://city/audio/courier_receipt.wav")
const ROUTES := [
	["Old Town print delivery", "Gradska tržnica", Vector3(142,49.6,-160), Vector3(-412,49.3,-11), 12],
	["Željo match programmes", "Grbavica blue stalls", Vector3(-3444,30.60,1112), Vector3(-2499,36.2,750), 16],
	["FK Sarajevo match programmes", "Ciglane bordo stalls", Vector3(-1602.5,71.92,-1847), Vector3(-1458,59.8,-1078), 16],
]
const REACH := 5.0

var player: CharacterBody3D
var atmosphere: Node
var inventory: RefCounted
var active := -1
var notice: Callable
var receipt := AudioStreamPlayer.new()
var marker: Label3D


func _ready() -> void:
	receipt.stream = RECEIPT
	receipt.volume_db = -17.0
	add_child(receipt)
	marker = Label3D.new()
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.modulate = Color("#e0c8a5")
	marker.outline_modulate = Color("#252625")
	marker.font_size = 39
	marker.pixel_size = .004
	marker.hide()
	add_child(marker)


func available_now() -> bool:
	return atmosphere.running and not atmosphere.is_night() and not atmosphere.is_mist() 		and player.ground_available and not player.flying and player.tram_car < 0 		and (not is_instance_valid(player.gear) or not player.gear.indoor)


func _key(route: int) -> String:
	return "courier:%d:%d" % [atmosphere.day_number, route]


func _near_board() -> int:
	for route in ROUTES.size():
		if not inventory.claimed.has(_key(route)) and _close(ROUTES[route][2]):
			return route
	return -1


func _close(point: Vector3) -> bool:
	return player.global_position.distance_squared_to(point) < REACH ** 2


func prompt() -> String:
	if not available_now():
		return ""
	if active >= 0:
		var route: Array = ROUTES[active]
		return "Y  Deliver to " + route[1] if _close(route[3]) else 			"%s · %d m" % [route[1], roundi(player.global_position.distance_to(route[3]))]
	var pickup := _near_board()
	if pickup >= 0:
		return "Y  %s · %d KM" % [ROUTES[pickup][0], ROUTES[pickup][4]]
	return ""


func map_positions() -> PackedVector2Array:
	var points := PackedVector2Array()
	if atmosphere.is_night() or atmosphere.is_mist():
		return points
	if active >= 0:
		var destination: Vector3 = ROUTES[active][3]
		points.append(Vector2(destination.x, destination.z))
	else:
		for index in ROUTES.size():
			if not inventory.claimed.has(_key(index)):
				var origin: Vector3 = ROUTES[index][2]
				points.append(Vector2(origin.x, origin.z))
	return points


func _physics_process(_delta: float) -> void:
	marker.hide()
	if not available_now():
		return
	var place := Vector3.INF
	if active >= 0:
		place = ROUTES[active][3]
		marker.text = "Courier drop-off"
	else:
		var best := 32.0 ** 2
		for index in ROUTES.size():
			var point: Vector3 = ROUTES[index][2]
			var distance := player.global_position.distance_squared_to(point)
			if distance < best and not inventory.claimed.has(_key(index)):
				best = distance
				place = point
		marker.text = "Day courier"
	if place.is_finite() and player.global_position.distance_squared_to(place) < 38.0 ** 2:
		marker.global_position = place + Vector3.UP * 1.9
		marker.show()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or event.physical_keycode != KEY_Y 			or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not available_now():
		return
	if interact():
		get_viewport().set_input_as_handled()


func interact() -> bool:
	if not available_now():
		return false
	if active < 0:
		active = _near_board()
		if active < 0:
			return false
		notice.call("Parcel picked up · " + ROUTES[active][1], 4.0)
		receipt.play()
		return true
	var route: Array = ROUTES[active]
	if not _close(route[3]):
		return false
	if not inventory.earn_cash(_key(active), route[4]):
		notice.call("Delivery could not be saved. Try again.", 4.0)
		return true
	active = -1
	receipt.play()
	notice.call("Delivered · +%d KM" % route[4], 4.0)
	return true
