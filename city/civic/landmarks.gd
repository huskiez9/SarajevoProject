extends Node3D

const Art := preload("res://city/art.gd")
const Plants := preload("res://city/civic/plants.gd")
const CLUBS := preload("res://city/civic/clubs.gd")
const FLAG_SHADER := preload("res://city/civic/flag.gdshader")
const FLAME_SHADER := preload("res://city/civic/flame.gdshader")
const FLAG_DESIGN := preload("res://city/civic/republic_flag.png")
const KINGDOM_SHIELD := preload("res://city/civic/tvrtko_shield.png")

func _ready() -> void:
	name = "CivicLandmarks"
	_eternal_flame()
	_tvrtko()
	_kosevo_public_spaces()
	var cloth := ShaderMaterial.new()
	cloth.shader = FLAG_SHADER
	cloth.set_shader_parameter("design", FLAG_DESIGN)
	var pole := Art.paint("Metal")
	_flag(Vector3(317, 74.04, -81), -.3, cloth, pole)
	_flag(Vector3(-1257, 61.53, -61), .27, cloth, pole)
	_flag(Vector3(-1222, 61.53, -66), .27, cloth, pole)
	_flag(Vector3(-1882, 54.2, 71), .6, cloth, pole)
	_flag(Vector3(155.0,49.78,-172.0), -.38, cloth, pole, .92)
	_flag(Vector3(-1647.7,73.13,-1854), .54, cloth, pole)
	_stadium_sign("KOŠEVO", CLUBS.NAMES[1], Vector3(-1602.5,71.92,-1847.0), 2.81, CLUBS.COLORS[1])
	_stadium_sign("GRBAVICA", CLUBS.NAMES[0], Vector3(-3444.11,30.60,1112.44), -2.93, CLUBS.COLORS[0])

func _kosevo_public_spaces() -> void:
	var track := Node3D.new()
	track.name = "Koševo Trackside"
	add_child(track)
	_wayfinding(track, Vector3(-1481, 77.195, -2040), -.65, "KOŠEVO\nATLETSKA STAZA")
	_track_terrace(track, Vector3(-1500, 77.516, -2022))
	_track_terrace(track, Vector3(-1501, 79.414, -2040))
	_snack_kiosk(track, Vector3(-1457, 75.779, -2036), .38)
	_shelter(track, Vector3(-1458, 75.511, -2016), .33)
	_shelter(track, Vector3(-1457, 75.338, -2004), .33)
	for point: Vector3 in [Vector3(-1482, 76.455, -2024), Vector3(-1485, 76.093, -2008),
			Vector3(-1492, 76.082, -1995), Vector3(-1499, 76.216, -1981)]:
		_bench(track, point, .62)
		_path_lamp(track, point + Vector3(-1.1, .06, 0))
	Plants.trees(track, [[-1450, 75.919, -2047, 9.8], [-1448, 75.494, -2034, 10.5],
		[-1446, 75.138, -2016, 9.5], [-1452, 75.146, -1997, 8.8]], 1)

	var park := Node3D.new()
	park.name = "Park Jezero–Betanija"
	add_child(park)
	_wayfinding(park, Vector3(-1720, 95.679, -2044), -.5, "PARK JEZERO\nBETANIJA")
	_shelter(park, Vector3(-1733, 94.380, -2075), 1.43)
	_picnic_table(park, Vector3(-1733, 94.380, -2075), 1.43)
	for point: Vector3 in [Vector3(-1734, 94.145, -2062), Vector3(-1726, 95.605, -2058),
			Vector3(-1740, 92.745, -2078), Vector3(-1724, 96.079, -2067)]:
		_bench(park, point, -1.2)
	Plants.trees(park, [[-1745, 91.545, -2087, 10.5], [-1735, 93.788, -2088, 8.5],
		[-1727, 95.597, -2086, 10.4]], 0)


func _site_prop(parent: Node3D, at: Vector3, facing: float) -> Node3D:
	var prop := Node3D.new()
	prop.position = at
	prop.rotation.y = facing
	parent.add_child(prop)
	return prop


func _wayfinding(parent: Node3D, at: Vector3, facing: float, title: String) -> void:
	var sign := _site_prop(parent, at, facing)
	for x in [-.95, .95]:
		_box(sign, Vector3(.14, 2.25, .14), Vector3(x, .94, 0), Art.paint("DarkWood"), true)
	_box(sign, Vector3(2.25, .82, .14), Vector3(0, 1.66, 0), Art.paint("DarkWood"), true)
	_text(sign, title, Vector3(0, 1.66, .083), .0069)


func _text(parent: Node3D, title: String, at: Vector3, pixel_size: float) -> void:
	var label := Label3D.new()
	label.font = Art.STREET_FONT
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.text = title
	label.font_size = 34
	label.pixel_size = pixel_size
	label.outline_size = 0
	label.modulate = Color("#f0dfbb")
	label.position = at
	parent.add_child(label)


func _bench(parent: Node3D, at: Vector3, facing: float) -> void:
	var seat := _site_prop(parent, at, facing)
	var wood := Art.paint("DarkWood")
	var stone := Art.paint("Trim")
	for x in [-.70, .70]:
		_box(seat, Vector3(.17, .55, .62), Vector3(x, .17, 0), stone)
		_box(seat, Vector3(.10, .57, .11), Vector3(x, .67, -.25), wood)
	_box(seat, Vector3(1.85, .10, .60), Vector3(0, .45, 0), wood, true)
	_box(seat, Vector3(1.85, .24, .09), Vector3(0, .83, -.26), wood, true)


func _path_lamp(parent: Node3D, at: Vector3) -> void:
	var iron := Art.paint("StreetIron")
	_ring(parent, .06, .10, 3.0, at + Vector3.UP * 1.39, iron, 8)
	_box(parent, Vector3(.32, .40, .32), at + Vector3.UP * 2.97, Art.paint("LanternGlass"))
	_ring(parent, .045, .26, .22, at + Vector3.UP * 3.26, iron, 8)


func _shelter(parent: Node3D, at: Vector3, facing: float) -> void:
	var shelter := _site_prop(parent, at, facing)
	var wood := Art.paint("DarkWood")
	for x in [-2.55, 2.55]:
		for z in [-1.23, 1.23]:
			_box(shelter, Vector3(.20, 3.85, .20), Vector3(x, 1.00, z), wood, true)
	_box(shelter, Vector3(5.82, .18, 3.18), Vector3(0, 2.92, 0), wood)
	for side in [-1.0, 1.0]:
		var roof := _box(shelter, Vector3(5.95, .13, 1.77),
			Vector3(0, 3.17, side * .82), Art.paint("TileRoof"))
		roof.rotation.x = side * .25


func _track_terrace(parent: Node3D, at: Vector3) -> void:
	var terrace := _site_prop(parent, at, PI * .5)
	var concrete := Art.paint("TerraceConcrete")
	var seat := Art.paint("KosevoSeats")
	# Recess the foundations into the slope and face the seating east toward the track.
	for row in 4:
		var top := .19 + .28 * row
		var z := 1.18 - .79 * row
		_box(terrace, Vector3(9.4, top + 1.2, .79),
			Vector3(0, (top - 1.2) * .5, z), concrete, true)
		for side in [-1.0, 1.0]:
			_box(terrace, Vector3(3.62, .13, .29),
				Vector3(side * 2.39, top + .15, z - .11), seat, true)


func _picnic_table(parent: Node3D, at: Vector3, facing: float) -> void:
	var table := _site_prop(parent, at, facing)
	var wood := Art.paint("DarkWood")
	for x in [-.82, .82]:
		_box(table, Vector3(.18, 1.06, .96), Vector3(x, .16, 0), wood)
	_box(table, Vector3(2.22, .12, .83), Vector3(0, .77, 0), wood, true)
	for z in [-.70, .70]:
		_box(table, Vector3(2.22, .12, .33), Vector3(0, .47, z), wood, true)


func _snack_kiosk(parent: Node3D, at: Vector3, facing: float) -> void:
	var kiosk := _site_prop(parent, at, facing)
	var wood := Art.paint("DarkWood")
	_box(kiosk, Vector3(4.4, .45, 2.85), Vector3(0, .08, 0), Art.paint("Plinth"), true)
	_box(kiosk, Vector3(4.25, 2.37, 2.70), Vector3(0, 1.33, 0), Art.paint("LargeOchre"), true)
	_box(kiosk, Vector3(2.5, 1.05, .08), Vector3(0, 1.45, 1.39), Art.paint("ArcadeDisplay"))
	_box(kiosk, Vector3(2.75, .12, .46), Vector3(0, .91, 1.51), wood, true)
	_box(kiosk, Vector3(2.45, .40, .09), Vector3(0, 2.20, 1.41), wood)
	_text(kiosk, "KIOSK KOŠEVO", Vector3(0, 2.20, 1.47), .0075)
	var canopy := _box(kiosk, Vector3(4.6, .10, 1.20), Vector3(0, 2.47, 1.80), Art.paint("Awning"))
	canopy.rotation.x = .18
	_box(kiosk, Vector3(4.68, .25, 3.04), Vector3(0, 2.63, 0), Art.paint("TileRoof"))


func _eternal_flame() -> void:
	var memorial := Node3D.new()
	memorial.name = "Vječna vatra"
	memorial.position = Vector3(-615.25, 50.67, -87.3)
	memorial.rotation.y = -PI * .5
	add_child(memorial)
	var stone := Art.paint("Trim")
	var polished := Art.paint("LedgeStone")
	var iron := Art.paint("Metal")
	_box(memorial, Vector3(2.8, 3.05, .30), Vector3(0,.99,-.71), polished)
	_box(memorial, Vector3(2.43, .62, 1.7), Vector3(0,-.10,-.14), stone, true)
	_box(memorial, Vector3(2.12, .12, 1.42), Vector3(0,.258,-.14), polished)
	for side in [-1.0, 1.0]:
		_box(memorial, Vector3(.25, 2.61, .43), Vector3(side*1.27, 1.31,-.48), stone)
	_box(memorial, Vector3(2.98, .21, .47), Vector3(0, 2.64,-.48), stone)
	var inscription := Label3D.new()
	inscription.font = Art.STREET_FONT
	inscription.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	inscription.text = "VJEČNA VATRA\n6. APRIL 1945."
	inscription.font_size = 55
	inscription.pixel_size = .0056
	inscription.modulate = Color("#81513a")
	inscription.outline_size = 0
	inscription.position = Vector3(0,1.93,-.542)
	memorial.add_child(inscription)
	_ring(memorial, .31, .39, .20, Vector3(0,.41,.25), iron, 14)
	_ring(memorial, .56, .31, .23, Vector3(0,.595,.25), iron, 14)
	var lip := TorusMesh.new()
	lip.inner_radius = .48
	lip.outer_radius = .56
	lip.rings = 14
	lip.ring_segments = 6
	_mesh(memorial, lip, Vector3(0,.71,.25), iron)
	for index in 5:
		var angle := float(index)*TAU/5.0
		var shape := QuadMesh.new()
		shape.size = Vector2(.57, .78 + float(index % 3) * .12)
		var flame := ShaderMaterial.new()
		flame.shader = FLAME_SHADER
		flame.set_shader_parameter("phase", float(index)*2.2)
		var sprite := _mesh(memorial, shape, Vector3(cos(angle)*.18,1.06,sin(angle)*.18+.25), flame)
		sprite.rotation.y = angle
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := OmniLight3D.new()
	glow.position = Vector3(0,.95,.42)
	glow.light_color = Color("#ffad52")
	glow.light_energy = 1.25
	glow.omni_range = 3.2
	memorial.add_child(glow)

func _tvrtko() -> void:
	var statue := Node3D.new()
	statue.name = "Kralj Tvrtko I Kotromanić"
	statue.position = Vector3(-1258.6, 43.06, -98.06)
	statue.rotation.y = .24
	add_child(statue)
	var granite := Art.paint("Concrete")
	var stone := Art.paint("LedgeStone")
	var bronze := Art.paint("Copper")
	_box(statue, Vector3(2.75,.58,2.35), Vector3(0,-.12,0), stone, true)
	_box(statue, Vector3(2.46,.19,2.1), Vector3(0,.25,0), granite, true)
	_box(statue, Vector3(1.96,2.49,1.68), Vector3(0,1.59,0), granite, true)
	_box(statue, Vector3(2.22,.21,1.94), Vector3(0,2.89,0), stone)
	var plaque := Label3D.new()
	plaque.font = Art.STREET_FONT
	plaque.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	plaque.text = "TVRTKO I\nKOTROMANIĆ"
	plaque.font_size = 54
	plaque.pixel_size = .0046
	plaque.outline_size = 0
	plaque.modulate = Color("#c0ab7c")
	plaque.position = Vector3(0,1.91,.854)
	statue.add_child(plaque)

	var figure := Node3D.new()
	figure.position.y = 3.01
	statue.add_child(figure)
	var robe := _ring(figure,.48,.72,1.65,Vector3(0,.82,-.05),bronze,9)
	robe.scale.z = .69
	for side in [-1.0,1.0]:
		_ball(figure, Vector3(.38,.25,.62), Vector3(side*.31,.13,.18),bronze)
		var fold := _beam(figure, Vector3(side*.61,.13,-.37),
			Vector3(side*.37,1.82,-.42), .13,.15,bronze)
		fold.scale.z = .80
	var body := _ring(figure,.56,.46,1.07,Vector3(0,2.10,0),bronze,8)
	body.scale.z = .69
	_ring(figure,.45,.45,.13,Vector3(0,1.76,0),bronze,10).scale.z = .74
	_ball(figure, Vector3(.44,.56,.43),Vector3(0,2.88,.045),bronze)
	_ball(figure, Vector3(.30,.38,.32),Vector3(0,2.72,.17),bronze)
	_ball(figure, Vector3(.11,.16,.13),Vector3(0,2.89,.27),bronze)
	_ring(figure,.232,.207,.16,Vector3(0,3.13,.048),bronze,9)
	for index in 8:
		var angle := float(index)*TAU/8
		_ring(figure,.019,.052,.14,Vector3(cos(angle)*.21,3.255,sin(angle)*.21+.048),bronze,4)
	_beam(figure,Vector3(-.42,2.47,0),Vector3(-.81,2.3,.11),.23,.19,bronze)
	_beam(figure,Vector3(-.81,2.3,.11),Vector3(-.84,2.94,.26),.20,.13,bronze)
	var palm := _ball(figure,Vector3(.26,.33,.13),Vector3(-.84,3.04,.275),bronze)
	palm.rotation.z = -.12
	for index in 4:
		_ball(figure,Vector3(.055,.18,.077),Vector3(-.94 + index*.055,3.2,.28),bronze)
	_beam(figure,Vector3(.42,2.46,0),Vector3(.74,1.79,.42),.22,.14,bronze)
	_ball(figure,Vector3(.24,.23,.19),Vector3(.73,1.69,.49),bronze)
	var shield := Sprite3D.new()
	shield.texture = KINGDOM_SHIELD
	shield.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shield.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shield.pixel_size = .016
	shield.modulate = Color("#c9c7b5")
	shield.position = Vector3(.74,1.12,.575)
	shield.rotation.z = .15
	figure.add_child(shield)
	var backing := _ball(figure,Vector3(.64,.94,.12),Vector3(.74,1.18,.511),bronze)
	backing.rotation.z = .15
	_beam(figure,Vector3(-.34,1.73,.31),Vector3(-.69,.33,.37),.10,.064,bronze)
	_beam(figure,Vector3(-.58,1.70,.33),Vector3(-.18,1.83,.33),.09,.07,bronze)

func _flag(at: Vector3, angle: float, cloth: Material, pole: Material, size := 1.0) -> void:
	var mount := Node3D.new()
	mount.position = at
	mount.rotation.y = angle
	mount.scale = Vector3.ONE * size
	add_child(mount)
	_ring(mount,.14,.21,.30,Vector3(0,.045,0),Art.paint("Plinth"),8)
	_ring(mount,.035,.056,3.1,Vector3(0,1.55,0),pole,8)
	_ball(mount, Vector3(.16,.16,.16), Vector3(0,3.10,0),pole)
	var fabric := PlaneMesh.new()
	fabric.orientation = PlaneMesh.FACE_Z
	fabric.size = Vector2(2.5, 1.25)
	fabric.subdivide_width = 18
	fabric.subdivide_depth = 6
	_mesh(mount, fabric, Vector3(1.27,2.37,0.0), cloth)

func _stadium_sign(title: String, club: String, at: Vector3, facing: float, tint: Color) -> void:
	var marker := Node3D.new()
	marker.position = at
	marker.rotation.y = facing
	add_child(marker)
	var stone := Art.paint("StadiumWall")
	for x in [-1.73,1.73]:
		_box(marker,Vector3(.33,4.62,.42),Vector3(x,2.12,0),stone,true)
	var board := StandardMaterial3D.new()
	board.albedo_color = tint.darkened(.46)
	board.roughness = .91
	_box(marker,Vector3(3.79,.73,.22),Vector3(0,4.20,0),board,true)
	var plaque := Label3D.new()
	plaque.font = Art.STREET_FONT
	plaque.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	plaque.text = title + "\n" + club
	plaque.font_size = 36
	plaque.pixel_size = .008
	plaque.outline_size = 0
	plaque.modulate = Color("#e4ddc7")
	plaque.position = Vector3(0,4.20,.12)
	marker.add_child(plaque)


func _mesh(parent: Node3D, shape: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part

func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material,
		solid := false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	var part := _mesh(parent, shape, at, material)
	if solid:
		part.create_convex_collision()
	return part

func _ring(parent: Node3D, top: float, bottom: float, height: float, at: Vector3,
		material: Material, segments: int) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = segments
	shape.rings = 1
	return _mesh(parent, shape, at, material)

func _ball(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 10
	shape.rings = 5
	var part := _mesh(parent, shape, at, material)
	part.scale = size
	return part

func _beam(parent: Node3D, start: Vector3, finish: Vector3, bottom: float, top: float,
		material: Material) -> MeshInstance3D:
	var axis := (finish - start).normalized()
	var right := axis.cross(Vector3.FORWARD).normalized()
	var part := _ring(parent, top, bottom, start.distance_to(finish), (start+finish)*.5, material, 8)
	part.basis = Basis(right, axis, right.cross(axis)).orthonormalized()
	return part
