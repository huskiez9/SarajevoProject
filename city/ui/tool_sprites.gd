extends RefCounted

const Stock := preload("res://city/civic/black_market_stock.gd")
const FLASHLIGHT := "Flashlight"
const GRAPPLE := "Grappling hook"
const LOCKPICK := "Lockpick"
const START_TOOLS := [FLASHLIGHT, GRAPPLE, LOCKPICK]
const TOOL_KEYS := [KEY_4, KEY_5, KEY_6]
const TOOL_HINTS := ["4 Equip · L Toggle", "5 Equip · Right-click Throw · R Reel", "6 Equip · Hold P Pick lock"]
const ATLAS := preload("res://city/ui/sprites/tools.png")
const AMMO_ATLAS := preload("res://city/ui/sprites/ammunition.png")
const FINISH_TILE := preload("res://city/ui/menu_steel.png")
const WEAPON_ATLAS := preload("res://city/ui/sprites/weapon_icons.png")
const WEAPONS := [Stock.PISTOL, Stock.SHOTGUN, Stock.RIFLE]
const DEALER_ATLAS := preload("res://city/ui/sprites/black_market_gear.png")
const DEALER_ART := [Stock.LONGLINE, Stock.WINCH, Stock.HOODED_LAMP, Stock.GLOVES,
	Stock.SOFT_POUCH, Stock.SLING, Stock.FELT, Stock.PICKS]
const CELL_SIZE := 192

static var shop_finishes: Dictionary[Texture2D, ImageTexture] = {}
static var textures: Dictionary[String, Texture2D] = {}


static func texture_for(item: String) -> Texture2D:
	var index := START_TOOLS.find(item)
	var dealer_index := DEALER_ART.find(item)
	var weapon_index := WEAPONS.find(item)
	var ammo_index := Stock.AMMO.values().find(item)
	if weapon_index >= 0 or ammo_index >= 0:
		if not textures.has(item):
			var source := WEAPON_ATLAS if weapon_index >= 0 else AMMO_ATLAS
			textures[item] = atlas_cell(_weathered_shop_atlas(source), maxi(weapon_index, ammo_index), 3)
		return textures[item]
	if index < 0 and dealer_index < 0:
		return null
	if not textures.has(item):
		textures[item] = atlas_cell(DEALER_ATLAS, dealer_index, 4) if dealer_index >= 0 else atlas_cell(ATLAS, index, 3)
	return textures[item]



static func _weathered_shop_atlas(source: Texture2D) -> Texture2D:
	if shop_finishes.has(source):
		return shop_finishes[source]
	var image := source.get_image()
	var finish := FINISH_TILE.get_image()
	if image.is_compressed() and image.decompress() != OK:
		return source
	if finish.is_compressed() and finish.decompress() != OK:
		return source
	image.resize(144, 48, Image.INTERPOLATE_NEAREST)
	finish.resize(72, 48, Image.INTERPOLATE_LANCZOS)
	for y in image.get_height():
		for x in image.get_width():
			var ink := image.get_pixel(x, y)
			if ink.a <= 0.0:
				continue
			var grit := finish.get_pixel((x * 3) % 72, (y * 2) % 48).get_luminance()
			var light := .79 + grit * 1.15
			image.set_pixel(x, y, Color(ink.r * light, ink.g * light, ink.b * light, ink.a))
	image.resize(576, 192, Image.INTERPOLATE_NEAREST)
	shop_finishes[source] = ImageTexture.create_from_image(image)
	return shop_finishes[source]


static func atlas_cell(atlas: Texture2D, index: int, columns: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = Rect2((index % columns) * CELL_SIZE,
		floori(float(index) / columns) * CELL_SIZE, CELL_SIZE, CELL_SIZE)
	texture.filter_clip = true
	return texture
