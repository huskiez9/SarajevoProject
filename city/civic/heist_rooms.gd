extends RefCounted

const Heists := preload("res://city/civic/landmark_heists.gd")
const Art := preload("res://city/art.gd")
const Loot := preload("res://city/civic/house_loot.gd")
const WALL_TEXTURES := ["bay_plaster","plaster","bay_plaster","limestone","ochre_plaster",
	"limestone","plaster","limestone","ochre_plaster","limestone"]
const INDOOR_GUARD_COUNTS := [1, 1, 2, 2, 2, 3, 3, 4, 4, 5]
const FLOOR_TEXTURES := ["wood","bazaar_oak","wood","setts","pavers",
	"slate_paving","bazaar_oak","pavers","market_pavers","limestone_ledge"]


static func build(parent: Node3D, job: Array) -> Dictionary:
	var kind: int = job[3]
	var job_index := Heists.JOBS.find(job)
	var depth := float(job[6]) + 2.0 + job_index * 1.05
	var width := 9.5 + job_index * .80
	var ceiling := 3.60 if kind == Heists.Room.HOME else 4.7 + (depth-10.0)*.21
	var main := Color(job[4])
	var accent := Color(job[5])
	var wall := _textured(WALL_TEXTURES[job_index], main, .75)
	var trim := _textured("limestone_ledge", accent.lightened(.24), 1.08)
	var timber := _textured("bazaar_oak", Color("#a09482"), 1.05)
	var recess := _textured("wood", Color("#766151"), 1.10)
	var floor := _textured(FLOOR_TEXTURES[job_index], Color("#b3a899"), .81)
	var slab := _textured("limestone",Color("#999083"),1.05)
	var fabric := _textured("tile_grain", Color("#644b49") if kind != Heists.Room.MOSQUE else Color("#575b50"),1.0)
	var z := 3.4 - depth * .5
	_box(parent, Vector3(0,-.12,z), Vector3(width,.24,depth), floor, true)
	_box(parent, Vector3(0,ceiling+.10,z), Vector3(width,.20,depth), timber, true)
	for side: float in [-1.0,1.0]:
		_box(parent, Vector3(side*(width*.5-.10),ceiling*.5,z), Vector3(.20,ceiling,depth), wall, true)
		_box(parent, Vector3(0,ceiling*.5,z+side*(depth*.5-.10)), Vector3(width,ceiling,.20), wall, true)
		_box(parent, Vector3(side*(width*.5-.22),.21,z), Vector3(.08,.39,depth-.4), trim)
		_box(parent, Vector3(side*(width*.5-.20),2.97,z), Vector3(.08,.075,depth-.4), trim)
		for bay in int(depth / 2.05):
			var along := 2.10 - bay*2.05
			_window_bay(parent,side*(width*.5-.24),along,side,kind,trim,recess,timber,wall)
			if bay%2 == 0 and kind != Heists.Room.HOME:
				var pilaster := Vector3(side*(width*.5-.36),ceiling*.5,along-.96)
				_box(parent,pilaster,Vector3(.25,ceiling-.12,.24),trim)
				_box(parent,Vector3(pilaster.x,.20,pilaster.z),Vector3(.40,.38,.38),slab)
				_box(parent,Vector3(pilaster.x,ceiling-.22,pilaster.z),Vector3(.48,.22,.40),trim)
	if kind == Heists.Room.HOME or kind == Heists.Room.THEATRE:
		for bay in int(depth/1.1):
			_box(parent,Vector3(0,ceiling-.16,2.90-bay*1.10),Vector3(width-.15,.30,.20),timber)
	for side: float in [-1.0,1.0]:
		_box(parent,Vector3(side*.93,.015,z),Vector3(.085,.026,depth-.50),trim)
	var altar_z := 4.55-depth
	var door := Vector3(0,1.11,3.22)
	_box(parent,door,Vector3(1.22,2.22,.10),trim)
	_box(parent,door-Vector3(0,0,.068),Vector3(.99,2.02,.035),recess)
	_box(parent,Vector3(.35,1.05,3.12),Vector3(.09,.11,.08),trim)

	if kind == Heists.Room.HOME:
		for side: float in [-1.0,1.0]:
			_box(parent,Vector3(side*(width*.5-.73),.32,z),Vector3(.93,.64,depth*.63),slab,true)
			_box(parent,Vector3(side*(width*.5-.73),.69,z),Vector3(.91,.12,depth*.61),wall)
		_box(parent,Vector3(0,.024,z),Vector3(1.66,.037,depth*.58),fabric)
	elif kind == Heists.Room.MOSQUE:
		for row in int(depth / 1.32)-2:
			var along := 1.08-row*1.32
			_box(parent,Vector3(0,.019,along),Vector3(width*.72,.025,1.22),fabric)
			_box(parent,Vector3(0,.036,along-.48),Vector3(width*.69,.012,.038),trim)
		_box(parent,Vector3(0,1.36,altar_z-.74),Vector3(1.45,2.64,.13),recess)
		_box(parent,Vector3(0,2.61,altar_z-.69),Vector3(1.50,.11,.13),trim)
	elif kind in [Heists.Room.CHURCH, Heists.Room.SYNAGOGUE]:
		for side: float in [-1.0,1.0]:
			for row in range(3 if kind == Heists.Room.SYNAGOGUE else 5):
				_box(parent,Vector3(side*2.17,.38,1.40-row*1.35),
					Vector3(1.60,.72,.47),recess,true)
				_box(parent,Vector3(side*2.17,.74,1.40-row*1.35),
					Vector3(1.62,.075,.48),timber)
		_box(parent,Vector3(0,.014,z),Vector3(1.28,.024,depth*.75),fabric)
	elif kind == Heists.Room.THEATRE:
		for side: float in [-1.0,1.0]:
			for index in 5:
				_box(parent,Vector3(side*(1.8+index*.41),1.65,altar_z+.36),
					Vector3(.31,3.25,.39),wall if index%2==0 else trim)
		_box(parent,Vector3(0,.04,altar_z+.2),Vector3(width*.72,.075,2.2),trim)
	else:
		for side: float in [-1.0,1.0]:
			for index in 3:
				var row := Vector3(side*(width*.5-1.02),1.20,-.45-index*2.13)
				_box(parent,row,Vector3(.67,2.25,1.52),recess,true)
				for level in 3:
					_box(parent,row+Vector3(-side*.37,-.62+level*.63,0),
						Vector3(.09,.10,1.47),trim)
					for book in 5:
						_box(parent,row+Vector3(-side*.38,-.40+level*.63,-.55+book*.25),
							Vector3(.08,.29+float(book%3)*.067,.17),wall if book%2==0 else trim)

	_box(parent,Vector3(0,.19,altar_z-.76),Vector3(3.9,.34,.34),slab)
	_box(parent,Vector3(0,2.82,altar_z-.78),Vector3(3.6,.14,.15),trim)
	_signature(parent,job_index,width,altar_z,wall,recess,trim)
	_partition_hall(parent, job_index, kind, width, depth, wall, trim, recess)
	var plinth := _artifact_plinth(parent, job_index, width, depth, slab, trim, recess)
	var item := Loot.build(parent, plinth + Vector3.UP * .61, [job[1], .56])
	var glass := _paint(Color("#c79c62"),.42)
	var lamps: Array[Vector3] = [Vector3(0,2.99,1.37), Vector3(0,3.03,z), Vector3(0,2.99,altar_z+1.13)]
	if job_index >= 4:
		lamps.append(Vector3(-width * .32, 2.85, altar_z + 2.5))
		lamps.append(Vector3(width * .32, 2.85, altar_z + 2.5))
	for pos in lamps:
		var drop := ceiling-pos.y-.18
		_box(parent,pos+Vector3.UP*(drop*.5+.13),Vector3(.035,drop,.035),recess)
		_box(parent,pos,Vector3(.24,.28,.24),glass)
		_box(parent,pos+Vector3.UP*.15,Vector3(.33,.075,.33),recess)
		_box(parent,pos-Vector3.UP*.15,Vector3(.31,.070,.31),recess)
		var light := OmniLight3D.new()
		light.position = pos - Vector3.UP*.22
		light.light_color = Color("#ffe4bf")
		light.light_energy = 1.15
		light.omni_range = 7.5
		parent.add_child(light)
	return {"prop": item, "reach": Vector3(plinth.x, .10, plinth.z + .88),
		"patrols": _patrol_routes(job_index, width, depth)}


static func _partition_hall(parent: Node3D, job: int, kind: int, width: float, depth: float,
		wall: Material, trim: Material, timber: Material) -> void:
	if job == 0:
		# A low bench gives the first room one forgiving place to break sight.
		_box(parent, Vector3(-1.5, .53, -.5), Vector3(1.4, 1.06, .42), timber, true)
		return
	var count := 1 + floori(job / 3.0)
	for index in count:
		var along := 1.0 - (depth - 4.8) * float(index + 1) / (count + 1)
		var middle := (1.0 if (job + index) % 2 == 0 else -1.0) * minf(.9, width * .07)
		var length := width * (.40 + job * .012)
		var height := 1.85 + job * .055
		var screen := timber if kind in [Heists.Room.HOME, Heists.Room.MOSQUE, Heists.Room.THEATRE] else wall
		_box(parent, Vector3(middle, height * .5, along), Vector3(length, height, .36), screen, true)
		_box(parent, Vector3(middle, height, along), Vector3(length + .14, .14, .48), timber)
		_box(parent, Vector3(middle, .15, along), Vector3(length + .14, .30, .49), trim)
		var bays := maxi(2, floori(length / 1.12))
		for bay in bays + 1:
			var x := middle - length * .5 + length * float(bay) / bays
			_box(parent, Vector3(x, height * .5, along), Vector3(.15, height, .45), trim)
			if bay < bays and screen == timber:
				for side in [-1.0, 1.0]:
					var panel := Vector3(x + length / bays * .5, height * .62, along + side * .194)
					_box(parent, panel, Vector3(length / bays * .67, height * .43, .04), wall)
	if job >= 4:
		var length := 2.0 + job * .12
		for side in [-1.0, 1.0]:
			var at := Vector3(side * width * .185, 1.12, 3.4 - depth + 1.0 + length * .5)
			_box(parent, at, Vector3(.26, 2.24, length), wall, true)
			_box(parent, at + Vector3.UP * 1.10, Vector3(.38, .15, length + .12), trim)


static func _artifact_plinth(parent: Node3D, job: int, width: float, depth: float,
		slab: Material, trim: Material, timber: Material) -> Vector3:
	# Different buildings put the piece in different alcoves or behind a side display.
	var stash_columns := [0.0, -.19, .21, -.23, .27, -.27, 0.0, .27, -.27, .28]
	var offsets := [2.0, 2.0, 2.5, 2.5, 1.85, 2.15, 1.95, 2.25, 1.70, 1.85]
	var plinth := Vector3(width * stash_columns[job], .52, 3.4 - depth + offsets[job])
	_box(parent, plinth, Vector3(1.30, 1.04, .82), slab, true)
	_box(parent, plinth + Vector3.UP * .50, Vector3(1.43, .105, .89), trim)
	if job >= 2:
		for side in [-1.0, 0.0, 1.0]:
			var display := Vector3(side * width * .245, .54, 3.4 - depth + 1.85)
			if absf(display.x - plinth.x) < 1.5:
				continue
			_box(parent, display, Vector3(1.22, 1.08, .71), timber, true)
			_box(parent, display + Vector3.UP * .56, Vector3(1.29, .12, .77), trim)
			_box(parent, display + Vector3.UP * .78, Vector3(.35, .35, .32), slab)
	return plinth


static func _patrol_routes(job: int, width: float, depth: float) -> Array[PackedVector3Array]:
	var routes: Array[PackedVector3Array] = []
	var front := -.65
	var back := 3.4 - depth + .85
	var count: int = INDOOR_GUARD_COUNTS[job]
	for index in count:
		var side := -1.0 if index % 2 == 0 else 1.0
		var bays := ceili(count * .5) if side < 0 else floori(count * .5)
		var lane := width * .5 - (1.85 if job >= 8 else 1.65)
		var bay := int(index / 2.0)
		var start := lerpf(front, back, float(bay) / bays)
		var end := lerpf(front, back, float(bay + 1) / bays)
		routes.append(PackedVector3Array([
			Vector3(side * lane, .035, start - .5),
			Vector3(side * lane, .035, end + .5),
		]))
	return routes



static func _window_bay(parent: Node3D, x: float, z: float, side: float, kind: int,
		stone: Material, recess: Material, timber: Material, wall: Material) -> void:
	var at := Vector3(x,1.94,z)
	var frame := timber if kind == Heists.Room.HOME else stone
	var panel := wall if kind == Heists.Room.ARCHIVE else recess
	_box(parent,at,Vector3(.095,1.74,1.03),panel)
	for end: float in [-.57,.57]:
		_box(parent,at+Vector3(-side*.11,0,end),Vector3(.23,1.74,.115),frame)
	_box(parent,at+Vector3(-side*.14,-.91,0),Vector3(.33,.14,1.36),frame)
	_box(parent,at+Vector3(-side*.19,-1.01,0),Vector3(.39,.068,1.43),frame)
	if kind in [Heists.Room.CHURCH,Heists.Room.SYNAGOGUE,Heists.Room.MOSQUE]:
		for block in 9:
			var angle := (block+.5)*PI/9.0
			var part := _box(parent,at+Vector3(-side*.09,.78+sin(angle)*.61,cos(angle)*.57),
				Vector3(.24,.18,.14),frame)
			part.rotation.x = -angle
		if kind in [Heists.Room.CHURCH,Heists.Room.SYNAGOGUE]:
			var glass := _textured("stained",Color("#b1a18e"),1.0)
			for pane in 3:
				_box(parent,at+Vector3(-side*.055,.11,(pane-1)*.255),Vector3(.04,1.20,.225),glass)
	else:
		_box(parent,at+Vector3(-side*.10,.91,0),Vector3(.27,.12,1.17),frame)
	for bar: float in [-.23,.23]:
		_box(parent,at+Vector3(-side*.10,0,bar),Vector3(.125,1.61,.04),timber)
	_box(parent,at+Vector3(-side*.12,.11,0),Vector3(.14,.043,1.02),timber)


static func _signature(parent: Node3D, job: int, width: float, back: float,
		wall: Material, recess: Material, trim: Material) -> void:
	match job:
		0:
			for i in 4:
				var plate := CylinderMesh.new()
				plate.top_radius = .29 - i*.029
				plate.bottom_radius = plate.top_radius
				plate.height = .048
				plate.radial_segments = 10
				plate.material = trim if i%2==0 else recess
				var piece := MeshInstance3D.new()
				piece.mesh = plate
				piece.position = Vector3(-1.60+i*.46,1.76+i*.24,back-.93)
				piece.rotation.x = PI*.5
				parent.add_child(piece)
		1:
			for side: float in [-1.0,1.0]:
				_box(parent, Vector3(side*1.90,1.4,back-.68),Vector3(.44,2.8,.31),recess)
				_box(parent, Vector3(side*1.63,1.53,back-.59),Vector3(.14,2.5,.16),trim)
			_box(parent,Vector3(0,2.74,back-.59),Vector3(4.0,.24,.25),wall)
		2:
			for side: float in [-1.0,1.0]:
				for slat in 7:
					_box(parent,Vector3(side*(2.12+slat*.23),1.47,back-.57),Vector3(.055,2.15,.085),trim)
				_box(parent,Vector3(side*2.81,1.65,back-.57),Vector3(1.48,.075,.09),trim)
		3:
			for side: float in [-1.0,1.0]:
				_box(parent,Vector3(side*.77,1.43,back-.67),Vector3(.13,2.55,.17),trim)
		4:
			for side: float in [-1.0,1.0]:
				_box(parent,Vector3(side*.47,1.85,back-.58),Vector3(.81,2.01,.125),recess)
				for inset in 3:
					_box(parent,Vector3(side*(.19+inset*.24),1.95,back-.49),Vector3(.045,1.67,.08),trim)
		5:
			for side: float in [-1.0,1.0]:
				for band in 4:
					var y := 1.62+band*.24
					_box(parent,Vector3(side*2.03,y,back-.54),
						Vector3(.78-band*.14,.23,.085),trim if band%2==0 else wall)
		7:
			_box(parent,Vector3(0,2.54,back+2.10),Vector3(2.60,.14,.45),recess)
			for i in 5:
				_box(parent,Vector3((i-2.0)*.48,2.39,back+2.10),Vector3(.13,.23,.18),trim)
		8:
			for i in 7:
				_box(parent,Vector3(0,.36+i*.37,back-.52),
					Vector3(width*.86,.075,.06),trim if i%2==0 else wall)
		9:
			for side: float in [-1.0,1.0]:
				_box(parent,Vector3(side*2.30,1.61,back-.56),Vector3(.78,2.62,.16),wall)
				_box(parent,Vector3(side*2.30,2.84,back-.46),Vector3(.97,.15,.15),trim)


static func _textured(source: String, tint: Color, scale: float) -> StandardMaterial3D:
	var surface := _paint(tint)
	surface.albedo_texture = Art.texture_file(source)
	surface.uv1_triplanar = true
	surface.uv1_scale = Vector3.ONE*scale
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	return surface


static func _paint(color: Color, glow := 0.0) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = .91
	if glow > 0.0:
		surface.emission_enabled = true
		surface.emission = color
		surface.emission_energy_multiplier = glow
	return surface


static func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material, solid := false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	shape.material = material
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.position = at
	parent.add_child(part)
	if solid:
		part.create_convex_collision()
	return part
