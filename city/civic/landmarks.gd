extends Node3D

const Art := preload("res://city/art.gd")
const Plants := preload("res://city/civic/plants.gd")
const CLUBS := preload("res://city/civic/clubs.gd")
const FLAG_SHADER := preload("res://city/civic/flag.gdshader")
const FLAME_SHADER := preload("res://city/civic/flame.gdshader")
const FLAG_DESIGN := preload("res://city/civic/republic_flag_painted.png")
const KINGDOM_SHIELD := preload("res://city/civic/tvrtko_shield_painted.png")

var wall_washes: Array[SpotLight3D] = []
var previous_wash := -1.0
var atmosphere: Node


func _process(_delta: float) -> void:
	var night: float = atmosphere.night_amount if atmosphere != null else 0.0
	var energy := smoothstep(.18,.82,night) * 2.2
	if absf(energy - previous_wash) < .025:
		return
	previous_wash = energy
	for light in wall_washes:
		light.light_energy = energy
		light.visible = energy > .015


func _ready() -> void:
	name = "CivicLandmarks"
	_eternal_flame()
	_tvrtko()
	_facade_inscription("NARODNO POZORIŠTE", Vector3(-710.6, 56.60, 99.21), -3.12)
	_facade_inscription("GRADSKA TRŽNICA", Vector3(-486.30, 57.28, -82.35), .23)
	_kosevo_public_spaces()
	_olympic_heritage()
	_historic_places()
	var cloth := ShaderMaterial.new()
	cloth.shader = FLAG_SHADER
	cloth.set_shader_parameter("design", FLAG_DESIGN)
	var pole := Art.paint("Metal")
	_flag(Vector3(317, 74.04, -81), -.3, cloth, pole)
	_flag(Vector3(-1257, 69.24, -61), .27, cloth, pole)
	_flag(Vector3(-1222, 69.24, -66), .27, cloth, pole)
	_flag(Vector3(-1882, 54.2, 71), .6, cloth, pole)
	_flag(Vector3(155.0,49.78,-172.0), -.38, cloth, pole, .92)
	_flag(Vector3(-1647.7,73.13,-1854), .54, cloth, pole)
	_stadium_sign("KOŠEVO", CLUBS.NAMES[1], Vector3(-1602.5,71.92,-1847.0), 2.81, CLUBS.COLORS[1])
	_stadium_sign("GRBAVICA", CLUBS.NAMES[0], Vector3(-3444.11,30.60,1112.44), -2.93, CLUBS.COLORS[0])

func _facade_inscription(title: String, at: Vector3, facing: float) -> void:
	var inscription := Label3D.new()
	inscription.text = title
	inscription.font_size = 40
	inscription.pixel_size = .015
	inscription.outline_size = 0
	inscription.modulate = Color("#42392d")
	inscription.position = at
	inscription.rotation.y = facing
	add_child(inscription)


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


func _olympic_heritage() -> void:
	var trail := Node3D.new()
	trail.name = "Sarajevo 1984 Heritage"
	add_child(trail)
	var frame := _painted_matte(Color("#3c4951"))
	var enamel := _painted_matte(Color("#243e56"))
	var orange := _painted_matte(Color("#d96936"))
	var blue := _painted_matte(Color("#88bdc9"))
	var stone := Art.paint("LedgeStone")
	_olympic_marker(trail, "Koševo Opening", Vector3(-1593.0,71.97,-1847.0), 2.81,
		"STADION KOŠEVO", "Ceremonija otvaranja", "8. februar 1984.", 1.58,
		frame, enamel, orange, blue, stone)
	_olympic_marker(trail, "Zetra Ice Events", Vector3(-1500.0,67.89,-1525.0), PI*.5,
		"OLIMPIJSKA DVORANA ZETRA", "Hokej i umjetničko klizanje", "Zatvaranje · 19. februar 1984.", 1.58,
		frame, enamel, orange, blue, stone)
	_olympic_marker(trail, "Olympic Memorial", Vector3(-1038.55,43.15,-89.24), 0.0,
		"ZIMSKE OLIMPIJSKE IGRE", "Sarajevo 1984.", "8–19. februar 1984.", 1.21,
		frame, enamel, orange, blue, stone)


func _olympic_marker(parent: Node3D, title: String, at: Vector3, facing: float, heading: String,
		second: String, date: String, height: float, frame: Material, enamel: Material,
		orange: Material, blue: Material, stone: Material) -> void:
	var marker := _site_prop(parent, at, facing)
	marker.name = title
	# Long footings recess on the sloped approaches without blocking the walking lane.
	for x in [-1.10,1.10]:
		_box(marker,Vector3(.32,.35,.41),Vector3(x,-.075,0),stone)
		_box(marker,Vector3(.084,height+.31,.105),Vector3(x,height*.50-.12,0),frame)
	var cassette := _site_prop(marker,Vector3(0,height,0),0)
	_box(cassette,Vector3(2.67,1.17,.13),Vector3.ZERO,frame)
	_box(cassette,Vector3(2.60,1.10,.025),Vector3(0,0,.071),enamel)
	_box(cassette,Vector3(.15,1.10,.013),Vector3(-1.22,0,.09),orange)
	_box(cassette,Vector3(2.30,.026,.013),Vector3(.06,.11,.09),blue)
	# The offset strokes echo a skier's track and the menu's diagonal.
	for index in 3:
		var strip := _box(cassette,Vector3(.24,.035,.012),
			Vector3(1.04+index*.055,.48-index*.050,.09),orange if index == 0 else blue)
		strip.rotation.z = .53
	_olympic_caption(cassette,"SARAJEVO ’84",Vector3(-.06,.40,.10),.0041,Color("#e9aa70"))
	_olympic_caption(cassette,heading,Vector3(.07,.23,.10),.0050,Color("#f1ece2"))
	_olympic_caption(cassette,second,Vector3(.06,-.06,.10),.0049,Color("#b4d7df"))
	_olympic_caption(cassette,date,Vector3(.06,-.31,.10),.0045,Color("#f1ece2"))


func _olympic_caption(parent: Node3D, title: String, at: Vector3, size: float, ink: Color) -> void:
	var label := Label3D.new()
	label.font = Art.STREET_FONT
	label.font_size = 34
	var text_width := label.font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	label.pixel_size = minf(size,2.14 / maxf(1.0,text_width))
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.outline_size = 0
	label.double_sided = false
	label.modulate = ink
	label.text = title
	label.position = at
	parent.add_child(label)


func _historic_places() -> void:
	var square := _site_prop(self, Vector3.ZERO, 0.0)
	square.name = "Baščaršija Square"
	_bench(square, Vector3(137.55,49.635,-180.2), .22)
	_flower_box(square, Vector3(139.35,49.61,-180.20), .91, .22)
	_bench(square, Vector3(158.55,49.869,-174.75), -1.15)
	_cafe_table(square, Vector3(136.7,49.66,-181.7), .35, Color("#a99071"))
	_cafe_table(square, Vector3(160.6,49.94,-175.8), -.2, Color("#886244"))
	_cafe_table(square, Vector3(161.2,50.03,-171.4), .24, Color("#ad9170"))
	_coppersmith_lane()
	_cathedral_parvis()
	_riverfront_landmarks()


func _coppersmith_lane() -> void:
	var lane := _site_prop(self, Vector3.ZERO, 0.0)
	lane.name = "Kazandžiluk copper workshops"
	var shops := [
		Vector4(133.305,48.549,-125.186,-.422),
		Vector4(136.468,48.874,-120.021,2.72),
		Vector4(142.932,49.135,-119.771,-.422),
		Vector4(148.406,49.493,-117.313,-.422),
		Vector4(152.888,49.619,-112.648,2.72),
		Vector4(159.353,49.825,-112.398,-.422),
		Vector4(163.835,49.723,-107.732,2.72),
		Vector4(169.388,49.745,-107.892,-.422),
		Vector4(174.001,49.544,-103.519,2.72),
		Vector4(182.225,49.147,-94.96,-1.753),
	]
	var oak := Art.paint("DarkWood")
	var copper := _painted_metal(Color("#b96c44"), .49)
	var brass := _painted_metal(Color("#b99b64"), .42)
	for i in shops.size():
		var row: Vector4 = shops[i]
		var display := _site_prop(lane, Vector3(row.x,row.y,row.z), row.w)
		var width := 1.14 + float(i % 3) * .18
		_box(display, Vector3(width,.09,.38), Vector3(0,.81,0), oak)
		for x in [-.43,.43]:
			_box(display, Vector3(.07,.87,.32), Vector3(x,.40,0), oak)
		if i % 3 != 1:
			_box(display, Vector3(width,.79,.072), Vector3(0,1.32,-.17), oak)
			for column in 4:
				var x := (float(column)-1.5)*(.25 + width*.025)
				var radius := .132 + .021 * float((i + column) % 3)
				var plate := _ring(display, radius, radius*.85, .027,
					Vector3(x,1.27 + .25 * float(column % 2),-.118), brass if column % 3 == 0 else copper, 14)
				plate.rotation.x = PI * .5
				var rim := _ring(display, radius*.84, radius*.84, .011, plate.position + Vector3(0,0,.018), copper, 14)
				rim.rotation.x = PI * .5
		for cup in 4:
			var x := (float(cup)-1.5)*.24
			var height := .11 + float((i+cup)%3)*.039
			var at := Vector3(x,.855 + height*.5,.065)
			_ring(display, .042, .068, height, at, copper if cup % 2 else brass, 9)
			_beam(display, at+Vector3(.04,height*.27,.01), at+Vector3(.115,height*.48,.065), .014, .010, oak)
		if i in [0, 2, 5, 8]:
			var cloth := _painted_matte(Color("#876445") if i == 4 else Color("#562c29"))
			var shade := _box(display, Vector3(width+.23,.038,.53), Vector3(0,2.02,-.05), cloth)
			shade.rotation.x = .15
			_box(display, Vector3(width+.23,.11,.036), Vector3(0,1.95,.21), cloth)
		if i in [2, 6]:
			var jug := Vector3(-.43,.93,.07)
			_ring(display,.10,.12,.22,jug,copper,12)
			_ring(display,.047,.09,.15,jug+Vector3.UP*.17,brass,12)
		if i == 2:
			_workshop_embers(display)
		if i == 0:
			_box(display, Vector3(1.48,.26,.06), Vector3(0,1.78,-.155), Art.paint("BazaarGreen"))
			_text(display, "KAZANDŽILUK", Vector3(0,1.78,-.114), .0055)


func _workshop_embers(parent: Node3D) -> void:
	var iron := Art.paint("StreetIron")
	var at := Vector3(.72,.23,-.14)
	_ring(parent,.16,.12,.10,at,iron,10)
	_ring(parent,.047,.08,.24,at-Vector3.UP*.12,iron,10)
	var ember := StandardMaterial3D.new()
	ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember.albedo_color = Color("#ff9a3d")
	ember.emission_enabled = true
	ember.emission = Color("#ff8b31")
	ember.emission_energy_multiplier = .60
	var coal := SphereMesh.new()
	coal.radius = .018
	coal.height = .036
	coal.radial_segments = 6
	coal.rings = 2
	coal.material = ember
	for x in [-.046,0.0,.046]:
		_mesh(parent,coal,at+Vector3(x,.047,.03),ember)
	var sparks := GPUParticles3D.new()
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.gravity = Vector3(.09,.12,0)
	motion.spread = 22.0
	motion.initial_velocity_min = .42
	motion.initial_velocity_max = 1.10
	motion.scale_min = .27
	motion.scale_max = .70
	var fade := CurveTexture.new()
	fade.curve = Curve.new()
	fade.curve.add_point(Vector2(0,.65))
	fade.curve.add_point(Vector2(.20,1))
	fade.curve.add_point(Vector2(1,0))
	motion.scale_curve = fade
	sparks.position = at + Vector3.UP*.068
	sparks.amount = 8
	sparks.lifetime = .64
	sparks.randomness = .67
	sparks.process_material = motion
	sparks.draw_pass_1 = coal
	parent.add_child(sparks)


func _cathedral_parvis() -> void:
	var parvis := _site_prop(self, Vector3.ZERO, 0.0)
	parvis.name = "Trg fra Grge Martića"
	var monument := _site_prop(parvis, Vector3(-315.273,56.369,-123.793), -.21)
	monument.name = "Ivan Pavao II"
	var pedestal := Art.paint("CivicLimestone")
	var silver := _painted_metal(Color("#a8aaa1"), .38)
	_box(monument, Vector3(1.3,.29,1.17), Vector3(0,.11,0), pedestal, true)
	_box(monument, Vector3(.91,.20,.85), Vector3(0,.31,0), pedestal, true)
	var hem := _ring(monument, .30, .59, 1.58, Vector3(0,1.16,.02), silver, 12)
	hem.scale.z = .71
	var robe := _ring(monument, .34, .30, .86, Vector3(0,2.17,-.025), silver, 12)
	robe.scale.z = .72
	for i in 7:
		var angle := float(i) / 6.0 * PI
		var offset := Vector3(cos(angle),0,sin(angle))
		_beam(monument, offset*Vector3(.48,0,.31)+Vector3(0,.45,.04),
			offset*Vector3(.26,0,.18)+Vector3(0,1.92,.00), .071,.052,silver)
	var head := _ball(monument, Vector3(.38,.49,.40), Vector3(-.028,2.83,.055), silver)
	head.rotation.x = .24
	_ring(monument, .015,.182,.17, Vector3(-.03,3.075,.025), silver, 10)
	var left_hand := Vector3(-.56,2.25,.40)
	var right_hand := Vector3(.19,1.99,.32)
	_beam(monument, Vector3(-.25,2.39,.0), left_hand, .172,.100,silver)
	_beam(monument, Vector3(.26,2.38,-.02), right_hand, .167,.093,silver)
	_ball(monument, Vector3(.165,.19,.18), left_hand, silver)
	_ball(monument, Vector3(.15,.19,.17), right_hand, silver)
	_beam(monument, Vector3(-.65,.52,.38), Vector3(-.50,3.42,.44), .037,.036,silver)
	_beam(monument, Vector3(-.69,3.19,.44), Vector3(-.31,3.19,.44), .031,.029,silver)
	_flower_box(parvis, Vector3(-334.9,55.12,-119.75), 1.18, .25)
	_flower_box(parvis, Vector3(-313.9,56.321,-121.3), 1.26, -.16)
	_bench(parvis, Vector3(-317.7,56.386,-116.8), -.30)


func _riverfront_landmarks() -> void:
	var hall := _site_prop(self, Vector3.ZERO, 0.0)
	hall.name = "Vijećnica and Alifakovac riverfront"
	_bench(hall, Vector3(343,51.068,-78), -1.8)
	_bench(hall, Vector3(290,50.709,-64), .38)
	_flower_box(hall, Vector3(341.6,51.571,-79), 1.37, -.8)
	_flower_box(hall, Vector3(285.8,51.159,-66.0), 1.19, -.20)
	_cafe_table(hall, Vector3(372,46.588,-28.6), -.16, Color("#987b56"))
	_cafe_table(hall, Vector3(377,46.914,-21.8), -.14, Color("#7e784d"), false)
	_inat_terrace(hall)
	_facade_inscription("INAT KUĆA", Vector3(383.66,49.9,-22.20), .01)
	_wall_wash(hall, Vector3(307,52.1,-62.1), Vector3(311,62.6,-68.2))
	_wall_wash(hall, Vector3(329,51.5,-69), Vector3(327,62.8,-75.2))
	_wall_wash(hall, Vector3(318.0,52.1,-61.6), Vector3(318.6,67.1,-72.4))
	_wall_wash(hall, Vector3(342.9,51.4,-77.3), Vector3(339.0,67.0,-84.0))

	var presidency := _site_prop(self, Vector3.ZERO, 0.0)
	presidency.name = "Maršala Tita forecourt"
	var iron := Art.paint("StreetIron")
	for at: Vector3 in [
		Vector3(-1265,48.099,-66.4), Vector3(-1258,47.844,-68.4), Vector3(-1255,47.698,-69.4),
		Vector3(-1246,47.721,-71.98), Vector3(-1243,48.071,-72.87), Vector3(-1240,48.432,-73.73),
	]:
		_ring(presidency,.065,.095,.69,at + Vector3.UP*.34,iron,10)
		_ball(presidency,Vector3(.13,.12,.13),at+Vector3.UP*.70,iron)

	var academy := _site_prop(self, Vector3.ZERO, 0.0)
	academy.name = "Academy and Festina Lente"
	_bench(academy, Vector3(-960.2,41.438,202.4), .03)
	_bench(academy, Vector3(-936.2,41.609,200.9), -.12)
	_flower_box(academy, Vector3(-938,41.482,200.5), 1.27, .02)
	_wall_wash(academy, Vector3(-945,41.28,201), Vector3(-948.6,50.8,205.7))
	_festina_rail(academy)


func _inat_terrace(parent: Node3D) -> void:
	var veranda := _site_prop(parent, Vector3(382.44,46.61,-32.88), .077)
	veranda.name = "Inat kuća covered terrace"
	var oak := Art.paint("DarkWood")
	var stone := Art.paint("BridgeStone")
	_box(veranda,Vector3(10.9,.18,1.55),Vector3(0,-.08,-.76),stone,true)
	_box(veranda,Vector3(10.98,.16,.096),Vector3(0,.80,-1.48),oak)
	_box(veranda,Vector3(10.98,.082,.092),Vector3(0,.21,-1.48),oak)
	for i in 24:
		var x := -5.22 + float(i)*.454
		_box(veranda,Vector3(.061,.57,.068),Vector3(x,.50,-1.478),oak)
	for x in [-5.35,-3.57,-1.79,0.0,1.79,3.57,5.35]:
		_box(veranda,Vector3(.13,2.39,.14),Vector3(x,1.15,-1.42),oak)
		var brace := _box(veranda,Vector3(.089,.52,.077),Vector3(x+.13,2.06,-1.42),oak)
		brace.rotation.z = -.55
	var lean := _box(veranda,Vector3(11.35,.116,1.92),Vector3(0,2.42,-.77),Art.paint("TileRoof"))
	lean.rotation.x = -.19
	_box(veranda,Vector3(11.29,.18,.11),Vector3(0,2.21,-1.70),oak)
	var sign := _site_prop(veranda, Vector3(0,2.22,-1.764), PI)
	_text(sign,"INAT KUĆA",Vector3.ZERO,.0051)


func _festina_rail(parent: Node3D) -> void:
	var oak := Art.paint("DarkWood")
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://city/civic/bridge_light.gdshader")
	var segments := [
		[Vector3(-964.93,40.00,165.1),Vector3(-964.02,40.56,169.5),Vector3(-962.47,41.25,176.8),Vector3(-961.04,41.50,183.0)],
		[Vector3(-963.40,40.00,165.1),Vector3(-962.46,40.56,169.5),Vector3(-960.91,41.25,176.8),Vector3(-959.57,41.46,181.9)],
		[Vector3(-957.55,41.48,184.9),Vector3(-956.64,41.31,189.8),Vector3(-955.26,40.80,196.8)],
		[Vector3(-955.95,41.48,184.9),Vector3(-955.05,41.31,189.8),Vector3(-953.64,40.80,196.8)],
	]
	for points: Array in segments:
		for i in range(points.size()-1):
			var a: Vector3 = points[i]
			var b: Vector3 = points[i+1]
			_beam(parent, a + Vector3.UP*.97,b + Vector3.UP*.97,.062,.062,oak)
			_beam(parent, a + Vector3.UP*.85,b + Vector3.UP*.85,.019,.019,glow)


func _cafe_table(parent: Node3D, at: Vector3, angle: float, cloth: Color, umbrella := true) -> void:
	var table := _site_prop(parent, at, angle)
	var metal := Art.paint("StreetIron")
	var wood := Art.paint("DarkWood")
	_ring(table,.34,.34,.075,Vector3(0,.74,0),wood,14)
	_ring(table,.035,.033,.69,Vector3(0,.36,0),metal,8)
	_ring(table,.12,.21,.12,Vector3(0,.07,0),metal,8)
	for side in [-1.0,1.0]:
		var seat := _site_prop(table, Vector3(side*.65,0,0), side*PI*.5)
		_box(seat, Vector3(.35,.068,.35), Vector3(0,.42,0),wood)
		for x in [-.13,.13]:
			_box(seat, Vector3(.043,.80,.052), Vector3(x,.39,-.143),metal)
			_box(seat, Vector3(.040,.39,.048), Vector3(x,.195,.137),metal)
		_box(seat, Vector3(.29,.22,.047), Vector3(0,.67,-.155),wood)
	if umbrella:
		_ring(table,.024,.035,2.22,Vector3(0,1.11,0),wood,8)
		var fabric := _painted_matte(cloth)
		_ring(table,.075,.96,.32,Vector3(0,2.23,0),fabric,8)
		_ring(table,.961,.954,.077,Vector3(0,2.047,0),fabric,8)


func _flower_box(parent: Node3D, at: Vector3, width: float, angle: float) -> void:
	var planter := _site_prop(parent, at, angle)
	var stone := Art.paint("FrontageStone")
	var shrub := _painted_matte(Color("#4c613c"))
	_box(planter, Vector3(width,.41,.42), Vector3(0,.16,0),stone,true)
	_box(planter, Vector3(width+.08,.085,.51), Vector3(0,.398,0),stone)
	var blooms: Array = []
	for index in 7:
		var p := Vector3((float(index)/6.0-.5)*width*.91,.48,.05*cos(float(index)*2.7))
		_ball(planter,Vector3(.28,.27 + .04 * (index%3),.29),p,shrub)
		blooms.append([p.x,.43,p.z+.06,2 if index % 3 == 0 else 3,.33 + .045*(index%3)])
	Plants.understory(planter, blooms)


func _wall_wash(parent: Node3D, at: Vector3, target: Vector3) -> void:
	var light := SpotLight3D.new()
	light.position = at
	light.light_color = Color("#ffd6a1")
	light.spot_range = 23.0
	light.spot_angle = 42.0
	light.spot_attenuation = 1.22
	light.light_specular = .07
	light.light_energy = 0.0
	parent.add_child(light)
	light.look_at(target)
	wall_washes.append(light)


func _painted_metal(tint: Color, roughness: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = roughness
	surface.metallic = .66
	return surface


func _painted_matte(tint: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = .92
	return surface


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
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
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
	inscription.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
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
	plaque.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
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
	shield.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shield.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shield.pixel_size = .002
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
	plaque.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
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
