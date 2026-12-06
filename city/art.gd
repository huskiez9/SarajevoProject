extends RefCounted

const SURFACE_SHADER := preload("res://city/metric_surfaces.gdshader")
const RIVER_SHADER := preload("res://city/river.gdshader")
const TEXTURE_PATH := "res://city/retro_textures/"
const LARGE_STYLES := ["LargeLime", "LargeStone", "LargeOchre", "LargeBrick"]
const STREET_FONT := preload("res://city/civic/street_font.tres")
const TEXTURES := {
	"StadiumWall": ["bridge_stone", 3.0, 2],
	"GoalTimber": ["limestone_ledge", 1.2, 2],
	"NeighborhoodLawn": ["grass", 5.6],
	"YardGround": ["grass", 3.55],
	"GardenGround": ["ground", 3.45],
	"QuietGround": ["grass", 4.1],
	"SportsTurf": ["grass", 3.15],
	"PlayGravel": ["gravel", 2.95],
	"CourtSurface": ["court_detail", 4.3],
	"ParkingSurface": ["asphalt", 3.55],
	"PlaySteel": ["metal", .95, 2],
	"SquarePaving": ["square_stone", 3.2],
	"SquareLawn": ["grass", 4.3],
	"SquareCurb": ["limestone_ledge", 1.15, 2],
	"ChessLight": ["limestone", 1.4],
	"ChessDark": ["slate_paving", 1.4],
	"PeriodFacade": ["aged_stucco", 2.75, 1, 1],
	"ACHousing": ["ac_enamel", .66, 2],
	"StreetIron": ["iron_rail", .73, 2],
	"BazaarOak": ["bazaar_oak", .91, 2],
	"BazaarGreen": ["bazaar_green", .91, 2],
	"ACGrille": ["metal", .38, 2],
	"LargeLime": ["merchant_lime", 3.4, 1, 1], "LargeStone": ["civic_ashlar", 3.6, 1, 2],
	"LargeOchre": ["ochre_inn", 3.3, 1, 4], "LargeBrick": ["red_warehouse", 3.1, 1, 3],
	"LedgeStone": ["limestone_ledge", 2.25, 2], "LedgeWood": ["timber_ledge", 1.9, 2],
	"MosqueDoor": ["mosque_entrance", 1.0, 3], "ChurchDoor": ["church_entrance", 1.0, 3],
	"TramSteel": ["metal", 1.4, 2], "TramInset": ["asphalt", 2.1, 2],
	"Plinth": ["porch_plinth", 2.5, 2], "BayPlaster": ["bay_plaster", 2.25, 2],
	"Awning": ["woven_awning", 2.15, 2], "Terracotta": ["courtyard_terracotta", 1.4, 2],
	"PottedLeaves": ["leaf_detail", 1.6, 2], "HallMedallion": ["hall_medallion", 1.0, 3],
	"RoseGlass": ["rose_window", 1.0, 3],
	"ClockDial": ["clock_dial", 1.0, 3],
	"Ground": ["ground", 7.5], "Green": ["grass", 5.7], "Path": ["gravel", 3.5],
	"Water": ["water", 3.4], "Asphalt": ["asphalt", 4.4], "Bridge": ["asphalt", 3.2],
	"Pavers": ["pavers", 2.55], "Setts": ["setts", 2.55], "Paint": ["paint", 1.0],
	"FlatRoof": ["flat_roof", 5.4], "TileRoof": ["roof", 2.25],
	"SlateRoof": ["roof", 2.25], "WeatheredRoof": ["roof", 2.25], "Shed": ["wood", 2.4, 2],
	"Facade": ["plaster", 2.7, 1, 1], "Stone": ["limestone", 2.8, 1, 1],
	"Brick": ["brick", 2.8, 1, 1], "Industrial": ["industrial", 3.6, 1, 3],
	"Bazaar": ["bazaar", 2.3, 1, 4], "Apartment": ["apartment", 3.2, 1, 2],
	"Commercial": ["shop", 3.2, 1, 3], "Institution": ["institution", 2.9, 1, 2],
	"Utility": ["utility", 2.4, 1], "Sacred": ["sacred", 2.45, 1], "CityHall": ["hall", 2.8, 1],
	"HallTrim": ["hall_trim", 1.35, 2], "HallSteps": ["hall_trim", 1.35, 2], "Trim": ["limestone", 2.1, 2],
	"Concrete": ["concrete", 3.8, 2], "BridgeStone": ["bridge_stone", 2.7, 2],
	"DarkWood": ["wood", 1.9, 2], "Door": ["door", 1.0, 3], "BazaarDisplay": ["bazaar_display", 1.0, 3], "ArcadeDisplay": ["arcade_display", 1.0, 3],
	"ShopGlass": ["glass", 1.6, 2], "HistoricGlass": ["historic_glass", 1.15, 2],
	"StainedGlass": ["stained", 1.35, 2], "Metal": ["metal", 1.5, 2], "LanternGlass": ["limestone", 1.5, 2],
	"Lead": ["lead", 2.1, 2], "Copper": ["copper", 2.1, 2],
	"Bank": ["miljacka_fieldstone", 2.75, 2], "EarthBank": ["ground", 4.0, 2],
	"BridgeUnderside": ["concrete", 4.2, 2], "StoneUnderside": ["bridge_stone", 3.4, 2],
	"RiverBed": ["bed", 2.3],
	"KosevoSeats": ["terrace_kosevo", 2.7, 2], "GrbavicaSeats": ["terrace_grbavica", 2.7, 2],
	"TerraceConcrete": ["terrace_concrete", 2.8, 2], "TerraceRoof": ["terrace_roof", 2.7, 2],
	"ApotekaDisplay": ["apoteka_display", 1.0, 3], "ApotekaSign": ["apoteka_sign", 1.0, 3],
}
const PANEL_FILES := ["panel_home", "panel_home", "panel_home", "panel_office", "panel_store"]

const BUILDING_FACES := ["Facade", "Stone", "Brick", "Industrial", "Bazaar", "Apartment",
	"Commercial", "Institution", "Utility", "Sacred", "CityHall"]
const DETAIL := {
	"PeriodFacade": ["plaster_detail", 1.7, .23, "period_sash"],
	"Facade": ["limewashed_house", 2.55, .68, "panel_shutters"],
	"Stone": ["caravanserai_masonry", 2.65, .63, "panel_arched"],
	"Brick": ["townhouse_brick", 2.25, .71, "panel_bay"],
	"Industrial": ["seamed_workshop", 2.8, .58, "panel_workshop"],
	"Bazaar": ["bazaar_timbers", 2.1, .53, "panel_lattice"],
	"Apartment": ["plaster_detail", 2.9, .58, "panel_shutters"],
	"Commercial": ["shop_ochre", 2.4, .52, "panel_bay"],
	"Institution": ["han_whitewash", 2.8, .52, "panel_arched"],
	"Utility": ["seamed_workshop", 2.65, .57],
	"Sacred": ["mosque_ashlar", 2.65, .77],
	"CityHall": ["plaster_detail", 2.4, .13],
	"Trim": ["caravanserai_masonry", 1.5, .42],
	"BridgeStone": ["caravanserai_masonry", 1.95, .47],
	"FlatRoof": ["glazed_facade_detail", 3.15, .22],
	"TileRoof": ["tile_grain", 1.7, .38],
	"DarkWood": ["board_detail", 1.8, .48],
	"Asphalt": ["gravel", 1.6, .15],
	"Bridge": ["gravel", 1.6, .15],
	"BridgeUnderside": ["court_detail", 2.2, .20],
	"StoneUnderside": ["caravanserai_masonry", 1.95, .36],
	"Bank": ["caravanserai_masonry", 1.55, .27],
	"RiverBed": ["gravel", 1.4, .26],
	"Pavers": ["market_pavers", 2.8, .30],
	"Setts": ["market_pavers", 2.6, .51],
	"Path": ["court_detail", 2.9, .37],
	"Green": ["leaf_detail", 3.4, .23],
	"NeighborhoodLawn": ["leaf_detail", 4.8, .15],
	"YardGround": ["leaf_detail", 2.4, .24],
	"GardenGround": ["grass", 2.8, .30],
	"QuietGround": ["limestone", 3.5, .11],
	"ParkingSurface": ["gravel", 2.0, .12],
	"Ground": ["gravel", 3.1, .21],
	"Concrete": ["court_detail", 1.65, .30],
	"Plinth": ["limestone_ledge", 1.12, .35],
	"BayPlaster": ["limewashed_house", 1.82, .35],
	"Terracotta": ["tile_grain", .88, .24],
	"Awning": ["board_detail", 1.04, .12],
	"EarthBank": ["gravel", 1.45, .27],
	"SlateRoof": ["tile_grain", 1.43, .22],
	"WeatheredRoof": ["tile_grain", 1.71, .35],
	"LargeLime": ["limewashed_house", 2.25, .25],
	"LargeStone": ["limestone_ledge", 1.92, .29],
	"LargeOchre": ["ochre_plaster", 2.16, .28],
	"LargeBrick": ["townhouse_brick", 2.35, .38],
	"HallTrim": ["limestone_ledge", 1.12, .25],
	"HallSteps": ["limestone_ledge", 1.08, .24],
	"LedgeStone": ["caravanserai_masonry", 1.22, .19],
	"LedgeWood": ["board_detail", 1.32, .27],
}
const FIELD_LIMIT := 20
static var _field_boxes := PackedVector4Array()
static var _field_axes := PackedVector4Array()
static var _field_count := 0
static var _materials: Dictionary[String, ShaderMaterial] = {}

static func apply_mesh_materials(instance: MeshInstance3D) -> void:
	for surface in instance.mesh.get_surface_count():
		var original := instance.mesh.surface_get_material(surface)
		if original:
			var material := paint(original.resource_name)
			if material:
				instance.set_surface_override_material(surface, material)

# Callers share these materials. Duplicate one before changing instance-specific parameters.
static func paint(name: String) -> ShaderMaterial:
	if _materials.has(name):
		return _materials[name]
	var material := _build_material(name)
	if material:
		_materials[name] = material
	return material

static func _build_material(name: String) -> ShaderMaterial:
	if name in ["MiljackaWater", "BosnaWater", "Water"]:
		var water := ShaderMaterial.new()
		water.shader = RIVER_SHADER
		water.set_shader_parameter("water_tile", texture_file("water"))
		if name == "BosnaWater":
			water.set_shader_parameter("downstream", Vector2(0.12, -0.65))
			water.set_shader_parameter("river_tint", Color("#a3bba4"))
		return water
	var data: Array = TEXTURES.get(name, [])
	if data.is_empty():
		return null
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter("material_tile", texture_file(data[0]))
	mat.set_shader_parameter("tile_size", data[1])
	mat.set_shader_parameter("projection", data[2] if data.size() > 2 else 0)
	var panel: int = data[3] if data.size() > 3 else 0
	mat.set_shader_parameter("panel_style", panel)
	if name in ["Sacred", "CityHall"]:
		mat.set_shader_parameter("window_density", .86)
	elif name in ["Facade", "Stone", "Brick", "Utility"]:
		mat.set_shader_parameter("window_density", .47)
	if panel == 4:
		mat.set_shader_parameter("upper_facade_panel", texture_file("panel_shutters"))
	var detail: Array = DETAIL.get(name, [])
	var layered := not detail.is_empty()
	mat.set_shader_parameter("facade_panel", texture_file(detail[3] if detail.size() > 3 else PANEL_FILES[panel]))
	if layered:
		mat.set_shader_parameter("detail_tile", texture_file(detail[0]))
		mat.set_shader_parameter("detail_scale", detail[1])
		mat.set_shader_parameter("detail_strength", detail[2])
	var role := 0
	if name in ["Ground", "Green"]:
		role = 1
	elif name == "PeriodFacade" or name in BUILDING_FACES or name in LARGE_STYLES:
		role = 2
	elif name in ["FlatRoof", "TileRoof", "SlateRoof", "WeatheredRoof"]:
		role = 3
	elif name in ["Pavers", "Setts"]:
		role = 4
	elif name == "Path":
		role = 5
	mat.set_shader_parameter("surface_role", role)
	if name == "ACGrille":
		mat.set_shader_parameter("material_color", Vector3(.19, .22, .24))
	if name == "LanternGlass":
		mat.set_shader_parameter("material_color", Vector3(1.05, .71, .31))
		mat.set_shader_parameter("material_glow", .34)
	if name in LARGE_STYLES or name == "PeriodFacade":
		mat.set_shader_parameter("period_facade", true)
		mat.set_shader_parameter("facade_panel", texture_file("period_sash"))
	if name == "PlaySteel":
		mat.set_shader_parameter("material_color", Vector3(.82, 1.12, 1.17))
	elif name == "CourtSurface":
		mat.set_shader_parameter("material_color", Vector3(.83, .99, .88))
	elif name == "YardGround":
		mat.set_shader_parameter("material_color", Vector3(.93, 1.02, .88))
	if name == "SquareCurb":
		mat.set_shader_parameter("material_color", Vector3(.91, .97, 1.04))
	if name == "LargeBrick":
		mat.set_shader_parameter("material_color", Vector3(.89, .95, 1.03))
	if name == "SlateRoof":
		mat.set_shader_parameter("material_color", Vector3(.58, .78, 1.0))
	elif name == "WeatheredRoof":
		mat.set_shader_parameter("material_color", Vector3(.87, .77, .66))
	if name in LARGE_STYLES:
		mat.set_shader_parameter("large_style_code", LARGE_STYLES.find(name) + 1)
		mat.set_shader_parameter("carved_course", texture_file("carved_stringcourse"))
	if name in ["Facade", "Bazaar", "Apartment", "Commercial", "BayPlaster", "Utility"]:
		mat.set_shader_parameter("use_house_colors", true)
		mat.set_shader_parameter("house_colors", texture_file("house_colors"))
	if role != 0:
		mat.set_shader_parameter("region_map", texture_file("sarajevo_regions"))
	if role in [1, 4, 5]:
		mat.set_shader_parameter("ground_regions", texture_file("ground_regions"))
		_set_pitch_markings(mat)
	if role in [2, 3]:
		mat.set_shader_parameter("stadium_wall", texture_file("stadium_stone"))
		mat.set_shader_parameter("stadium_cover", texture_file("stadium_roof"))
	if role == 2:
		mat.set_shader_parameter("timber_ochre", texture_file("ochre_plaster"))
	if name in ["ShopGlass", "HistoricGlass", "StainedGlass", "Copper", "Metal"]:
		mat.set_shader_parameter("roughness", 0.56)
	return mat

static func _set_pitch_markings(material: ShaderMaterial) -> void:
	if _field_boxes.is_empty():
		_field_boxes.resize(FIELD_LIMIT)
		_field_axes.resize(FIELD_LIMIT)
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://city/stadium_fields.json"))
		_field_count = mini(data["fields"].size(), FIELD_LIMIT)
		for index in _field_count:
			var bounds: Array = data["fields"][index]
			var axis: Array = data["axes"][index]
			_field_boxes[index] = Vector4(bounds[0], bounds[1], bounds[2], bounds[3])
			_field_axes[index] = Vector4(axis[0], axis[1], 0.0, 0.0)
	material.set_shader_parameter("field_count", _field_count)
	material.set_shader_parameter("field_boxes", _field_boxes)
	material.set_shader_parameter("field_axes", _field_axes)

static func texture_file(name: String) -> Texture2D:
	return load(TEXTURE_PATH + name + ".png") as Texture2D
