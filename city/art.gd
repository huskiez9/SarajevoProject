extends RefCounted

const SURFACE_SHADER := preload("res://city/metric_surfaces.gdshader")
const RIVER_SHADER := preload("res://city/river.gdshader")
const TEXTURE_PATH := "res://city/retro_textures/"
const LARGE_STYLES := ["LargeLime", "LargeStone", "LargeOchre", "LargeBrick"]
const TEXTURES := {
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
	"Facade": ["plaster", 2.7, 1, 1], "Stone": ["limestone", 2.8, 1, 1],
	"Brick": ["brick", 2.8, 1, 1], "Industrial": ["industrial", 3.6, 1, 3],
	"Bazaar": ["bazaar", 2.3, 1, 4], "Apartment": ["apartment", 3.2, 1, 2],
	"Commercial": ["shop", 3.2, 1, 3], "Institution": ["institution", 2.9, 1, 2],
	"Utility": ["utility", 2.4, 1], "Sacred": ["sacred", 2.45, 1], "CityHall": ["hall", 2.8, 1],
	"HallTrim": ["hall_trim", 1.35, 2], "Trim": ["limestone", 2.1, 2],
	"Concrete": ["concrete", 3.8, 2], "BridgeStone": ["bridge_stone", 2.7, 2],
	"DarkWood": ["wood", 1.9, 2], "Door": ["door", 1.15, 2],
	"ShopGlass": ["glass", 1.6, 2], "HistoricGlass": ["historic_glass", 1.15, 2],
	"StainedGlass": ["stained", 1.35, 2], "Metal": ["metal", 1.5, 2],
	"Lead": ["lead", 2.1, 2], "Copper": ["copper", 2.1, 2],
	"Bank": ["bridge_stone", 3.0, 2], "RiverBed": ["bed", 2.3],
}
const PANEL_FILES := ["panel_home", "panel_home", "panel_home", "panel_office", "panel_store"]

const BUILDING_FACES := ["Facade", "Stone", "Brick", "Industrial", "Bazaar", "Apartment",
	"Commercial", "Institution", "Utility", "Sacred", "CityHall"]
const DETAIL := {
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
	"Bank": ["caravanserai_masonry", 2.2, .44],
	"FlatRoof": ["glazed_facade_detail", 3.15, .22],
	"TileRoof": ["tile_grain", 1.7, .38],
	"DarkWood": ["board_detail", 1.8, .48],
	"Door": ["board_detail", 1.55, .16],
	"Asphalt": ["court_detail", 3.7, .17],
	"Pavers": ["market_pavers", 2.8, .30],
	"Setts": ["market_pavers", 2.6, .51],
	"Path": ["court_detail", 2.9, .37],
	"Green": ["leaf_detail", 3.4, .23],
}
const FIELD_LIMIT := 20
static var _field_boxes := PackedVector4Array()
static var _field_axes := PackedVector4Array()
static var _field_count := 0

static func paint(name: String) -> ShaderMaterial:
	if name in ["MiljackaWater", "BosnaWater", "Water"]:
		var water := ShaderMaterial.new()
		water.shader = RIVER_SHADER
		water.set_shader_parameter("water_tile", texture_file("water"))
		if name == "BosnaWater":
			water.set_shader_parameter("downstream", Vector2(0.12, -0.65))
			water.set_shader_parameter("river_tint", Color("#a3bba4"))
		return water
	var data: Array = TEXTURES[name]
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter("material_tile", texture_file(data[0]))
	mat.set_shader_parameter("tile_size", data[1])
	mat.set_shader_parameter("projection", data[2] if data.size() > 2 else 0)
	var panel: int = data[3] if data.size() > 3 else 0
	mat.set_shader_parameter("panel_style", panel)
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
	elif name in BUILDING_FACES or name in LARGE_STYLES:
		role = 2
	elif name in ["FlatRoof", "TileRoof"]:
		role = 3
	elif name in ["Pavers", "Setts"]:
		role = 4
	elif name == "Path":
		role = 5
	mat.set_shader_parameter("surface_role", role)
	if name in ["Facade", "Stone", "Brick", "Industrial", "Bazaar", "Apartment", "Commercial", "Institution"] or name in LARGE_STYLES:
		mat.set_shader_parameter("large_variation", true)
		mat.set_shader_parameter("large_style_code", LARGE_STYLES.find(name) + 1)
		mat.set_shader_parameter("large_style_map", texture_file("large_facade_styles"))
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
