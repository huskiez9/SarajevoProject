extends RefCounted

const Tools := preload("res://city/ui/tool_sprites.gd")
const ATLAS := preload("res://city/ui/sprites/inventory.png")
const Heists := preload("res://city/civic/landmark_heists.gd")
const HEIST_ATLAS := preload("res://city/ui/sprites/landmark_artifacts.png")
const MARKET_ATLAS := preload("res://city/ui/sprites/local_goods.png")
const LOCAL_GOODS := {"Pivo": 0, "Sudžuk": 1, "Suho meso": 2, "Shoes": 3}
const WALLET_CASH := "Wallet cash"
const ITEMS := {
	"Clay pot": 0, "Copper bowl": 1, "Glazed jug": 2, "Brass candlestick": 3,
	"Wool spool": 4, "Amber beads": 5, "Brass compass": 6, "Pocket book": 7,
	"Spice tin": 8, "Carved spoon": 9, "Bundle of letters": 10, "Embroidered pouch": 11,
	"Perfume bottle": 12, "Tin cup": 13, "Painted plate": 14, "Silver brooch": 15,
	"Walnut comb": 16, "Inlaid keepsake box": 17, "Old silver coin": 18, "Blue glass vial": 19,
	"Fildžan": 20, "Copper džezva": 21, "Fez": 22, WALLET_CASH: 23,
	"Republic of Bosnia and Herzegovina flag": 24,
	"Miljacka print": 25, "Old Town rooftops print": 26, "Hills at dusk print": 27,
}
static var artifact_indexes := _artifact_indexes()
static var cached: Dictionary[String, Texture2D] = {}


static func _artifact_indexes() -> Dictionary:
	var indexes := {}
	for i in Heists.JOBS.size():
		indexes[Heists.JOBS[i][1]] = i
	return indexes


static func texture_for(item: String) -> Texture2D:
	if item.is_empty():
		return null
	var tool := Tools.texture_for(item)
	if tool != null:
		return tool
	if not cached.has(item):
		if artifact_indexes.has(item):
			cached[item] = Tools.atlas_cell(HEIST_ATLAS, artifact_indexes[item], 4)
		elif LOCAL_GOODS.has(item):
			cached[item] = Tools.atlas_cell(MARKET_ATLAS, LOCAL_GOODS[item], 4)
		else:
			cached[item] = Tools.atlas_cell(ATLAS, ITEMS.get(item, ITEMS["Inlaid keepsake box"]), 4)
	return cached[item]
