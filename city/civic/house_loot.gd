extends RefCounted

const Sprites := preload("res://city/ui/item_sprites.gd")

# Inventory name and the width of its pickup sprite in meters.
const ITEMS := [
	["Clay pot", .40],
	["Copper bowl", .38],
	["Glazed jug", .23],
	["Brass candlestick", .20],
	["Wool spool", .18],
	["Amber beads", .28],
	["Brass compass", .21],
	["Pocket book", .28],
	["Spice tin", .20],
	["Carved spoon", .11],
	["Bundle of letters", .24],
	["Embroidered pouch", .23],
	["Perfume bottle", .15],
	["Tin cup", .15],
	["Painted plate", .31],
	["Silver brooch", .17],
	["Walnut comb", .26],
	["Inlaid keepsake box", .27],
	["Old silver coin", .11],
	["Blue glass vial", .12],
]


static func entry(house: int, cache: int) -> Array:
	return ITEMS[posmod(house * 7 + cache * 11, ITEMS.size())]


static func build(parent: Node3D, at: Vector3, item: Array) -> Node3D:
	var prop := Sprite3D.new()
	prop.texture = Sprites.texture_for(item[0])
	prop.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	prop.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	prop.pixel_size = maxf(.20, item[1]) / 132.0
	prop.offset = Vector2(0, 72)
	prop.position = at
	parent.add_child(prop)
	return prop
