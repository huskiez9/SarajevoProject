extends RefCounted

const FLASHLIGHT := "Flashlight"
const GRAPPLE := "Grappling hook"
const LOCKPICK := "Lockpick"
const START_TOOLS := [FLASHLIGHT, GRAPPLE, LOCKPICK]
const ATLAS := preload("res://city/ui/sprites/tools.png")
const CELL_SIZE := 192

static var textures: Dictionary[String, Texture2D] = {}


static func texture_for(item: String) -> Texture2D:
	var index := START_TOOLS.find(item)
	if index < 0:
		return null
	if not textures.has(item):
		textures[item] = atlas_cell(ATLAS, index, 3)
	return textures[item]


static func atlas_cell(atlas: Texture2D, index: int, columns: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = Rect2((index % columns) * CELL_SIZE,
		floori(float(index) / columns) * CELL_SIZE, CELL_SIZE, CELL_SIZE)
	texture.filter_clip = true
	return texture
