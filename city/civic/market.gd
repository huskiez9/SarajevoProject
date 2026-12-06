extends Node3D

const Art := preload("res://city/art.gd")
const Clubs := preload("res://city/civic/clubs.gd")
const FLAG := preload("res://city/civic/republic_flag.png")
const FLAG_SHADER := preload("res://city/civic/flag.gdshader")
const PRINTS := [
	preload("res://city/civic/print_river.png"),
	preload("res://city/civic/print_roofs.png"),
	preload("res://city/civic/print_dusk.png"),
]
const GROUPS := [
	[Clubs.NAMES[0], preload("res://city/civic/tag_kolosijek.png"),
		[Vector3(-2499.67,36.13,750.12), Vector3(-2509.57,36.56,721.16), Vector3(-3083.96,33.41,878.41)],
		[-2.83, 1.82, .20]],
	[Clubs.NAMES[1], preload("res://city/civic/tag_bedem.png"),
		[Vector3(-1459.80,59.68,-1092.68), Vector3(-1509.95,59.29,-1092.21), Vector3(-1374.09,62.33,-1083.96)],
		[-.23, .29, 1.59]],
]
const GOODS := [
	[["Fildžan", 4], ["Copper džezva", 8]],
	[["Republic of Bosnia and Herzegovina flag", 7], ["Fez", 6]],
	[["Miljacka print", 6], ["Old Town rooftops print", 6], ["Hills at dusk print", 6]],
]
const STALLS := [
	["Coffee and copper", Vector3(147.0,49.24,-153.2), -.35, 0],
	["Flags and fezzes", Vector3(159.2,49.99,-170.1), -.75, 1],
	["Open-air print gallery", Vector3(-411.8,49.32,-10.0), 2.45, 2],
	["Coffee and copper", Vector3(108.4,49.25,-164.4), 1.20, 0],
]
const SEATING := [
	[Vector3(112,49.0,-164), .22], [Vector3(162,50.06,-167), 1.25],
	[Vector3(-414.2,49.27,-11), .8], [Vector3(153.5,49.57,-134.7), -.6],
	[Vector3(413,80.83,368.0), .54], [Vector3(416.35,80.47,363.4), .54],
]

enum StreetSetting { PRODUCE, COURTYARD, SHELTER }
const STREET_SETTINGS := [
	[Vector3(103,48.53,-156), .35, StreetSetting.PRODUCE],
	[Vector3(-408,48.82,8), .65, StreetSetting.PRODUCE],
	[Vector3(-1458,59.83,-1078), -.2, StreetSetting.PRODUCE],
	[Vector3(419,79.31,354), .54, StreetSetting.COURTYARD],
	[Vector3(522,88.28,372), -.8, StreetSetting.COURTYARD],
	[Vector3(-418,48.72,10), .60, StreetSetting.COURTYARD],
	[Vector3(-1252,49.34,36), -.3, StreetSetting.SHELTER],
	[Vector3(-2522,37.62,756), 1.1, StreetSetting.SHELTER],
]

var player: CharacterBody3D
var guide: VBoxContainer
var prompt: Label
var panel: PanelContainer
var menu: Label
var support: Label
var active := -1
var open_stall := -1
var showing_bag := false
var wallet := 32
var bag: Dictionary = {}
var message := ""
var stands: Dictionary = {}
var furniture: Dictionary = {}
var street_settings: Dictionary = {}
var labels: Dictionary = {}
var refresh := 0.0

var timber: Material
var copper: StandardMaterial3D
var iron: Material
var awning: Material
var white: StandardMaterial3D
var felt: StandardMaterial3D
var cloth: ShaderMaterial
var pictures: Array[StandardMaterial3D] = []

func _ready() -> void:
	timber = Art.paint("DarkWood")
	copper = _color(Color("#b07753"))
	copper.metallic = .18
	copper.roughness = .61
	iron = Art.paint("StreetIron")
	awning = Art.paint("Awning")
	white = _color(Color("#d8dad4"))
	felt = _color(Color("#853e3f"))
	cloth = ShaderMaterial.new()
	cloth.shader = FLAG_SHADER
	cloth.set_shader_parameter("design", FLAG)
	cloth.set_shader_parameter("cloth_width", 1.55)
	for picture: Texture2D in PRINTS:
		var art := _color(Color.WHITE)
		art.albedo_texture = picture
		art.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		pictures.append(art)
	prompt = Label.new()
	support = Label.new()
	guide.add_child(prompt)
	guide.add_child(support)
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#1e292bea")
	background.content_margin_left = 14
	background.content_margin_right = 14
	background.content_margin_top = 10
	background.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", background)
	menu = Label.new()
	panel.add_child(menu)
	guide.add_child(panel)
	panel.hide()

func _physics_process(delta: float) -> void:
	refresh -= delta
	if refresh <= 0:
		refresh = .35
		_place_nearby()
	active = -1
	var closest := 3.3
	if not player.flying and player.tram_car < 0:
		for id: int in stands:
			var stand: Node3D = stands[id]
			var to_player: Vector3 = player.global_position - stand.global_position
			var distance := to_player.length()
			var facing := stand.global_basis.z
			var forward := to_player.dot(facing)
			if distance < closest and absf(to_player.y) < 1.7 and forward > .15:
				var eyes := player.global_position + Vector3.UP * 1.45
				var counter := stand.global_position + Vector3.UP * 1.42 + facing * .55
				var ray := PhysicsRayQueryParameters3D.create(eyes, counter, 1, [player.get_rid()])
				if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					continue
				active = id
				closest = distance
	if open_stall != active:
		open_stall = -1
	if player.flying or player.tram_car >= 0:
		showing_bag = false
	prompt.text = "" if active < 0 or open_stall >= 0 or showing_bag else "E  Browse %s    I  Bag" % STALLS[active][0]
	_update_menu()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or not is_instance_valid(player):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or player.flying or player.tram_car >= 0:
		return
	var key: int = event.physical_keycode
	if key == KEY_ESCAPE and (showing_bag or open_stall >= 0):
		showing_bag = false
		open_stall = -1
	elif key == KEY_I:
		showing_bag = not showing_bag
		open_stall = -1
	elif key == KEY_E and active >= 0:
		showing_bag = false
		open_stall = -1 if open_stall == active else active
		message = ""
	elif open_stall >= 0 and key >= KEY_1 and key <= KEY_3:
		_purchase(key - KEY_1)
	else:
		return
	get_viewport().set_input_as_handled()

func _purchase(index: int) -> void:
	var products: Array = GOODS[STALLS[open_stall][3]]
	if index >= products.size():
		return
	var item: String = products[index][0]
	var price: int = products[index][1]
	if wallet < price:
		message = "You need %d more KM." % (price - wallet)
		return
	wallet -= price
	bag[item] = int(bag.get(item, 0)) + 1
	message = "Added %s to your bag." % item

func _update_menu() -> void:
	panel.visible = open_stall >= 0 or showing_bag
	if not panel.visible:
		return
	var lines := PackedStringArray()
	if showing_bag:
		lines.append("Bag    %d KM" % wallet)
		for item: String in bag:
			lines.append("%s  ×%d" % [item, bag[item]])
		if bag.is_empty():
			lines.append("Your bag is empty.")
		lines.append("I / Esc  Close")
	else:
		lines.append("%s    %d KM" % [STALLS[open_stall][0], wallet])
		var products: Array = GOODS[STALLS[open_stall][3]]
		for index in products.size():
			lines.append("%d  %s    %d KM" % [index + 1, products[index][0], products[index][1]])
		if not message.is_empty():
			lines.append(message)
		lines.append("E / Esc  Close    I  Bag")
	menu.text = "\n".join(lines)

func _place_nearby() -> void:
	for id in STALLS.size():
		if not stands.has(id):
			var root := _grounded(STALLS[id][1], STALLS[id][2], 165.0)
			if root:
				stands[id] = root
				_build_stall(root, STALLS[id][3], STALLS[id][0])
	for id in SEATING.size():
		if not furniture.has(id):
			var root := _grounded(SEATING[id][0], SEATING[id][1], 165.0)
			if root:
				furniture[id] = root
				_cafe(root)
	for id in STREET_SETTINGS.size():
		if not street_settings.has(id):
			var site: Array = STREET_SETTINGS[id]
			var root := _grounded(site[0], site[1], 240.0)
			if root:
				street_settings[id] = root
				_build_street_setting(root, site[2])
	support.text = ""
	var best := 39.0
	for i in GROUPS.size():
		var group: Array = GROUPS[i]
		for j in group[2].size():
			var position: Vector3 = group[2][j]
			var horizontal := Vector2(position.x - player.position.x, position.z - player.position.z).length()
			var id := Vector2i(i,j)
			if not labels.has(id):
				var heading: float = group[3][j]
				var sidewalk := position + Vector3(sin(heading), 0, cos(heading))
				var root := _grounded(sidewalk, heading, 125.0)
				if root:
					root.position.x = position.x
					root.position.z = position.z
					labels[id] = root
					_graffiti(root, group[1])
			if labels.has(id) and horizontal < best and absf(labels[id].position.y - player.position.y) < 8.0:
				support.text = "%s supporter block" % group[0]
				best = horizontal

func _grounded(at: Vector3, orientation: float, radius: float) -> Node3D:
	if Vector2(at.x-player.position.x, at.z-player.position.z).length() > radius:
		return null
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 5.5, at - Vector3.UP * 6.0,
		1, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < .61:
		return null
	var root := Node3D.new()
	root.position = hit.position
	root.rotation.y = orientation
	add_child(root)
	return root

func _build_stall(root: Node3D, kind: int, title: String) -> void:
	if kind != 2:
		_box(root, Vector3(2.0,.10,.79), Vector3(0,.91,0), timber, true)
		for x in [-.88,.88]:
			for z in [-.34,.34]:
				_box(root, Vector3(.085,2.46,.085), Vector3(x,1.16,z), timber)
		var roof := _box(root, Vector3(2.19,.075,.97), Vector3(0,2.37,0), awning)
		roof.rotation.x = -.13
		_box(root, Vector3(2.12,.15,.06), Vector3(0,2.25,.47), awning)
		_box(root, Vector3(1.87,.53,.08), Vector3(0,.50,-.35), timber)
		_sign(root, title, Vector3(0,2.23,.514), .0059)
	if kind == 0:
		for x in [-.64,-.29,.10,.54]:
			_pot(root, Vector3(x,.96,-.12))
		for x in [-.53,-.23,.08,.33,.56]:
			_cylinder(root, Vector3(x,.989,.24), .087,.087,.05,copper)
			_cylinder(root, Vector3(x,1.052,.24), .049,.062,.095,white)
			_cylinder(root, Vector3(x,1.103,.24), .039,.039,.01,iron)
	elif kind == 1:
		for x in [-.64,-.28,.20]:
			_cylinder(root, Vector3(x,1.072,.23), .113,.147,.217,felt)
			_box(root, Vector3(.024,.139,.027), Vector3(x+.105,1.147,.255), iron)
		_flag(root, Vector3(-.94,1.91,.41), .52)
		_flag(root, Vector3(.14,1.88,.41), .52)
	else:
		for x in [-1.10,1.10]:
			_box(root,Vector3(.08,1.94,.10),Vector3(x,.91,-.15),timber)
		_box(root,Vector3(2.29,.25,.08),Vector3(0,1.76,-.09),timber)
		_sign(root, title, Vector3(0,1.76,-.041), .0062)
		for i in PRINTS.size():
			var x := (i-1) * .83
			_box(root, Vector3(.69,.51,.07), Vector3(x,1.12,.10), timber, true)
			_panel(root,pictures[i],Vector2(.61,.44),Vector3(x,1.12,.144))
			for leg in [-.24,.24]:
				var stand := _box(root,Vector3(.065,1.17,.077),Vector3(x+leg,.57,.065),timber)
				stand.rotation.z = leg * -.38
			var rear := _box(root,Vector3(.068,1.09,.075),Vector3(x,.53,-.16),timber)
			rear.rotation.x = -.27

func _build_street_setting(root: Node3D, kind: StreetSetting) -> void:
	if kind == StreetSetting.PRODUCE:
		_box(root, Vector3(2.8,.12,1.05), Vector3(0,.89,0), timber, true)
		for x in [-1.16,1.16]:
			for z in [-.40,.40]:
				_box(root, Vector3(.09,2.24,.09), Vector3(x,1.01,z), timber)
		var shade := _box(root, Vector3(3.08,.09,1.32), Vector3(0,2.10,0), awning)
		shade.rotation.x = -.12
		for i in 4:
			var x := -.93 + i * .62
			_box(root, Vector3(.51,.14,.52), Vector3(x,1.02,0), timber)
			var produce := _color([Color("#9a7153"), Color("#8e914b"), Color("#a46b49"), Color("#737c4a")][i])
			for row in 2:
				for item in 3:
					_cylinder(root, Vector3(x-.15+item*.15,1.12,-.12+row*.22), .047,.065,.075,produce)
		for x in [-.96,.92]:
			_box(root, Vector3(.53,.36,.47), Vector3(x,.13,.76), timber,true)
		return

	_box(root, Vector3(2.10,.08,.43), Vector3(0,.44,0), timber,true)
	for x in [-.82,.82]:
		_box(root, Vector3(.07,.58,.39), Vector3(x,.19,0), iron)
		_box(root, Vector3(.06,.48,.05), Vector3(x,.65,-.18), iron)
	for y in [.64,.77]:
		_box(root, Vector3(2.10,.09,.05), Vector3(0,y,-.18), timber)

	if kind == StreetSetting.COURTYARD:
		var stone := Art.paint("Pavers")
		_cylinder(root, Vector3(1.54,.27,-.18),.23,.28,.63,stone,true)
		_cylinder(root, Vector3(1.54,.61,-.18),.31,.22,.14,stone,true)
		_cylinder(root, Vector3(1.54,.68,-.18),.23,.23,.02,iron)
		return

	for x in [-1.27,1.27]:
		_box(root, Vector3(.10,2.34,.11), Vector3(x,1.05,-.32), iron,true)
	var roof := _box(root, Vector3(2.93,.12,1.24), Vector3(0,2.15,.10), iron)
	roof.rotation.x = -.12
	_box(root, Vector3(2.57,.53,.06), Vector3(0,1.61,-.35), timber)
	_sign(root, "Čekaonica", Vector3(0,1.60,-.30), .015)

func _cafe(root: Node3D) -> void:
	_cylinder(root, Vector3(0,.743,0),.344,.344,.075,timber,true)
	_cylinder(root, Vector3(0,.35,0),.040,.056,.68,iron)
	_cylinder(root, Vector3(0,.035,0),.19,.21,.09,iron)
	for side in [-1.0,1.0]:
		var x: float = side * .65
		_box(root,Vector3(.37,.065,.39),Vector3(x,.44,0),timber,true)
		for w in [-.132,.132]:
			for z in [-.136,.136]:
				_box(root,Vector3(.035,.465,.038),Vector3(x+w,.21,z),iron)
		_box(root,Vector3(.06,.38,.39),Vector3(x+side*.17,.654,0),timber)
	_cylinder(root,Vector3(.05,.801,.02),.078,.078,.034,copper)
	_cylinder(root,Vector3(.05,.86,.02),.048,.055,.08,white)
	_box(root,Vector3(.245,.018,.36),Vector3(.1,.015,.96),iron)

func _pot(root: Node3D, at: Vector3) -> void:
	_cylinder(root, at + Vector3.UP*.094,.081,.13,.18,copper)
	_cylinder(root, at + Vector3.UP*.185,.096,.077,.032,copper)
	_cylinder(root, at + Vector3.UP*.20,.068,.068,.01,iron)
	var handle := _box(root, Vector3(.19,.024,.029), at + Vector3(.14,.143,0), timber)
	handle.rotation.z = .46

func _flag(root: Node3D, at: Vector3, scale_factor: float) -> void:
	var frame := Node3D.new()
	frame.position = at
	frame.scale = Vector3.ONE * scale_factor
	root.add_child(frame)
	_box(frame, Vector3(.027,.96,.028), Vector3(0,.02,0), iron)
	_panel(frame, cloth, Vector2(1.55,.78), Vector3(.78,0,0), true)

func _graffiti(root: Node3D, image: Texture2D) -> void:
	var art := Sprite3D.new()
	art.texture = image
	art.pixel_size = .016
	art.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	art.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	art.position = Vector3(-.22,1.66,0)
	root.add_child(art)

func _sign(root: Node3D, title: String, at: Vector3, size: float) -> void:
	var sign := Label3D.new()
	sign.text = title
	sign.font = Art.STREET_FONT
	sign.font_size = 40
	sign.pixel_size = size
	sign.modulate = Color("#e0d3b3")
	sign.outline_size = 5
	sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sign.position = at
	root.add_child(sign)

func _color(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .87
	return material

func _panel(root: Node3D, material: Material, size: Vector2, at: Vector3,
		fabric := false) -> void:
	var shape := PlaneMesh.new()
	shape.orientation = PlaneMesh.FACE_Z
	shape.size = size
	if fabric:
		shape.subdivide_width = 10
		shape.subdivide_depth = 4
	_mesh(root,shape,at,material)

func _box(root: Node3D, size: Vector3, at: Vector3, material: Material,
		solid := false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(root,shape,at,material,solid)

func _cylinder(root: Node3D, at: Vector3, top: float, bottom: float, height: float,
		material: Material, solid := false) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = 9
	shape.rings = 0
	_mesh(root,shape,at,material,solid)

func _mesh(root: Node3D, shape: Mesh, at: Vector3, material: Material,
		solid := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material
	part.position = at
	root.add_child(part)
	if solid:
		part.create_convex_collision()
	return part
