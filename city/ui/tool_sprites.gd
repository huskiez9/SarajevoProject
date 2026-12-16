extends RefCounted

const Stock := preload("res://city/civic/black_market_stock.gd")
const FLASHLIGHT := "Flashlight"
const GRAPPLE := "Grappling hook"
const LOCKPICK := "Lockpick"
const START_TOOLS := [FLASHLIGHT, GRAPPLE, LOCKPICK]
const ATLAS := preload("res://city/ui/sprites/tools.png")
const WEAPON_ATLAS := preload("res://city/ui/sprites/weapon_icons.png")
const WEAPONS := [Stock.PISTOL, Stock.SHOTGUN, Stock.RIFLE]
const DEALER_ATLAS := preload("res://city/ui/sprites/black_market_gear.png")
const DEALER_ART := [Stock.LONGLINE, Stock.WINCH, Stock.HOODED_LAMP, Stock.GLOVES,
	Stock.SOFT_POUCH, Stock.SLING, Stock.FELT, Stock.PICKS]
const CELL_SIZE := 192

static var textures: Dictionary[String, Texture2D] = {}


static func texture_for(item: String) -> Texture2D:
	var index := START_TOOLS.find(item)
	var dealer_index := DEALER_ART.find(item)
	var weapon_index := WEAPONS.find(item)
	if weapon_index >= 0:
		if not textures.has(item):
			textures[item] = atlas_cell(WEAPON_ATLAS, weapon_index, 3)
		return textures[item]
	if index < 0 and dealer_index < 0:
		return null
	if not textures.has(item):
		textures[item] = atlas_cell(DEALER_ATLAS, dealer_index, 4) if dealer_index >= 0 else atlas_cell(ATLAS, index, 3)
	return textures[item]



static func atlas_cell(atlas: Texture2D, index: int, columns: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = Rect2((index % columns) * CELL_SIZE,
		floori(float(index) / columns) * CELL_SIZE, CELL_SIZE, CELL_SIZE)
	texture.filter_clip = true
	return texture
