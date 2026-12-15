extends RefCounted

const Art := preload("res://city/art.gd")

# The station location is mapped; the detention room and its fixtures are fictional.
const STATION := "Policijska stanica Centar"
const ADDRESS := "Augusta Brauna 5"
const STOP := STATION
const ANCHOR := Vector3(-1770.08, 49.0, 110.36)
const ROOM_HEIGHT := 1050.0
const EXIT := Vector3(-1750.0, 48.0, 118.0)
const TRAM_TRACK := Vector3(-1755.012, 42.435, 188.967)
const TRAM_PLATFORM := Vector3(-1755.6, 42.97, 185.55)


static func add_wayfinding(parent: Node3D) -> void:
	var marker := Node3D.new()
	marker.name = "PoliceStationWayfinding"
	marker.position = Vector3(-1752.15, 48.2, 121.5)
	parent.add_child(marker)
	var iron := Art.paint("StreetIron")
	_box(marker, Vector3(0, .91, 0), Vector3(.075, 1.82, .075), iron)
	_box(marker, Vector3(0, 1.84, 0), Vector3(1.38, .45, .09), iron)
	for side: float in [-1.0, 1.0]:
		var station := Label3D.new()
		station.text = "POLICIJA CENTAR\nTRAMVAJ 3 · 65 m"
		station.font = Art.STREET_FONT
		station.pixel_size = .00145
		station.font_size = 31
		station.modulate = Color("#e9e0c6")
		station.position = Vector3(0, 1.84, side * .057)
		station.rotation.y = PI if side < 0 else 0.0
		marker.add_child(station)


static func build(parent: Node3D) -> Node3D:
	var room := Node3D.new()
	room.name = "CustodyCell"
	room.position = Vector3(ANCHOR.x, ROOM_HEIGHT, ANCHOR.z)
	parent.add_child(room)

	var plaster := Art.paint("PeriodFacade")
	var tile := Art.paint("CivicLimestone")
	var iron := Art.paint("StreetIron")
	var stone := Art.paint("Stone")
	var bedding := _matter("#69716d")
	var blanket := _matter("#50574d")
	var sign := _matter("#343f45")
	_box(room, Vector3(0, -.12, 0), Vector3(4.8, .24, 6.2), stone, true)
	_box(room, Vector3(0, 3.05, 0), Vector3(4.8, .20, 6.2), plaster, true)
	_box(room, Vector3(0, 1.5, 3.03), Vector3(4.8, 3, .22), plaster, true)
	_box(room, Vector3(0, 1.5, -3.03), Vector3(4.8, 3, .22), plaster, true)
	for side: float in [-1.0, 1.0]:
		_box(room, Vector3(side * 2.29, 1.49, 0), Vector3(.22, 3, 6.2), plaster, true)
		_box(room, Vector3(side * 2.17, .55, 0), Vector3(.07, 1.10, 6.0), tile)
		_box(room, Vector3(side * 2.14, 1.08, 0), Vector3(.11, .045, 6.0), iron)
	_box(room, Vector3(0, .55, 2.89), Vector3(4.4, 1.10, .06), tile)
	_box(room, Vector3(0, .55, -2.89), Vector3(4.4, 1.10, .06), stone)

	var barrier_z := -1.08
	for x in range(-8, 9):
		var at := Vector3(float(x) * .264, 1.48, barrier_z)
		_box(room, at, Vector3(.055, 2.96, .055), iron, true)
	for height in [.22, 1.27, 2.68]:
		_box(room, Vector3(0, height, barrier_z), Vector3(4.35, .075, .11), iron, true)
	_box(room, Vector3(.69, 1.29, barrier_z + .06), Vector3(.38, .27, .11), iron)
	_box(room, Vector3(.77, 1.29, barrier_z + .13), Vector3(.10, .075, .04), tile)

	_box(room, Vector3(-1.50, .33, 1.24), Vector3(1.16, .25, 2.46), iron, true)
	_box(room, Vector3(-1.50, .53, 1.24), Vector3(1.08, .16, 2.34), bedding, true)
	_box(room, Vector3(-1.50, .64, 1.05), Vector3(1.02, .065, 1.46), blanket)
	_box(room, Vector3(-1.50, .67, 2.13), Vector3(.80, .13, .39), _matter("#a5a197"))
	for z in [.22, 2.28]:
		_box(room, Vector3(-1.93, .14, z), Vector3(.085, .34, .09), iron)
		_box(room, Vector3(-1.06, .14, z), Vector3(.085, .34, .09), iron)

	_box(room, Vector3(1.83, .63, -.53), Vector3(.59, .36, .52), tile, true)
	_box(room, Vector3(1.98, .30, -.53), Vector3(.22, .56, .25), iron)
	_box(room, Vector3(1.89, .83, -.70), Vector3(.17, .12, .045), iron)

	_box(room, Vector3(0, 1.78, -2.844), Vector3(2.56, .52, .05), sign)
	_mark(room, STATION.to_upper(), Vector3(0, 1.82, -2.81), .0045)
	_mark(room, ADDRESS.to_upper(), Vector3(0, 1.64, -2.81), .0031)
	_box(room, Vector3(.0, 2.79, 1.01), Vector3(1.36, .14, .25), iron)
	_box(room, Vector3(.0, 2.70, 1.01), Vector3(1.19, .04, .15), _matter("#bdc8b7", true))
	_box(room, Vector3(.0, 2.75, -2.11), Vector3(.73, .13, .19), iron)
	_box(room, Vector3(.0, 2.67, -2.11), Vector3(.63, .036, .14), _matter("#e4c286", true))
	_light(room, Vector3(.02, 2.59, .99), "#e1e9d7", .74, 6.3)
	_light(room, Vector3(0, 2.55, -2.19), "#f4c681", 1.35, 5.0)
	return room


static func _box(root: Node3D, center: Vector3, size: Vector3, surface: Material, solid := false) -> void:
	var primitive := BoxMesh.new()
	primitive.size = size
	var model := MeshInstance3D.new()
	model.mesh = primitive
	model.material_override = surface
	model.position = center
	root.add_child(model)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = size
		shape.shape = bounds
		body.add_child(shape)
		model.add_child(body)


static func _matter(html: String, glowing := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(html)
	material.roughness = .87
	if glowing:
		material.emission_enabled = true
		material.emission = material.albedo_color
	return material


static func _light(room: Node3D, at: Vector3, color: String, energy: float, distance: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(color)
	lamp.light_energy = energy
	lamp.omni_range = distance
	lamp.shadow_enabled = true
	room.add_child(lamp)


static func _mark(room: Node3D, words: String, at: Vector3, scale: float) -> void:
	var label := Label3D.new()
	label.text = words
	label.position = at
	label.pixel_size = scale
	label.font_size = 25
	label.outline_size = 0
	label.modulate = Color("#e8e4ce")
	room.add_child(label)
