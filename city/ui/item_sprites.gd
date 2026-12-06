extends RefCounted

const Tools := preload("res://city/ui/tool_sprites.gd")
const WALLET_CASH := "Wallet cash"

const SHAPES := {
	"pot": ["....xxxxx....", "...xmlalmx...", "....xdddx....", "...xlllllx...", "..xlammmddx..",
		"..xlammmddx..", "..xmmmmdddx..", "...xdddddx...", "....xxxxx...."],
	"bowl": ["..xxxxxxxx..", ".xallllllax.", "xlddddddddlx", "xmmlllllmmmx",
		".xammdddmdx.", "..xmmddddx..", "...xxxxxx..."],
	"jug": ["....xxxx......", "...xalmdx.....", "....xmddxxx...", "....xaldxalx..", "...xalmdxxlx..",
		"..xalmmddxxx..", "..xammmddx....", "...xddddx.....", "....xxxx......"],
	"bottle": ["....xxxx....", "....xalx....", "....xmlx....", "...xammlx...", "..xalmmmdx..",
		"..xaamlmdx..", "..xammdddx..", "...xxxxxx..."],
	"candle": [".....ax.....", "....alax....", ".....x......", "....xalx....", "....xaldx...",
		".....xdx....", ".....xdx....", "...xxldmxx..", "..xlllmmddx.", "...xxxxxxx.."],
	"spool": ["...xxxxxx...", "..xallaamx..", "...xalmdx...", "...xmmddx...", "...xllmdx...",
		"...xmmddx...", "..xalmddmx..", "...xxxxxx..."],
	"beads": ["...xx.xx....", "..xlaxalx...", ".xxmx.xmxx..", "xlax...xlax.", "xmxx...xxmx.",
		".xx.....xx..", "..xlaxxlax..", "...xdmdmx...", "....xax.....", ".....x......"],
	"compass": ["....xxxx....", "...xallaax..", "..xammmmdmx.", "..xmamamddx.", "..xmmalmddx.",
		"..xmdmdmddx.", "...xdddddx..", "....xxxxx..."],
	"book": ["..xxxxxxxx..", ".xallmlmmmx.", ".xalaxamddx.", ".xalmamdddx.", ".xalmmddddx.",
		".xamddddddx.", ".xaxaaaaadx.", "..xxxxxxxx.."],
	"tin": ["...xxxxxx...", "..xalaalmx..", "..xmmmmddx..", "..xalalddx..", "..xammmddx..",
		"..xammmddx..", "..xddddddx..", "...xxxxxx..."],
	"spoon": [".......xxx..", "......xalax.", ".....xalddx.", ".....xmddx..", "....xmdxx...",
		"...xldx.....", "..xldx......", ".xldx.......", ".xxx........"],
	"letters": ["............", "...xxxxxxx..", "..xalalalmx.", ".xxdaxadax..", "xalaallmdx..",
		"xmdaxddddx..", ".xxdmmddx...", "...xxxxx...."],
	"pouch": [".....xx.....", "....xalx....", "...xalala...", "...xddddx...", "..xalmlddx..",
		"..xladaamx..", "..xammmddx..", "...xxxxxx..."],
	"cup": ["..xxxxxxx...", ".xalaalmdxx.", ".xmmmmmddalx", ".xalaldxxxmx", ".xamlddx.xx.",
		"..xddddxxxx.", "...xxxxxx..."],
	"plate": ["...xxxxxx...", "..xalaalax..", ".xalddddldx.", "xaldlmmldddx", "xalmdmmldddx",
		".xallmddddx.", "..xddddddx..", "...xxxxxx..."],
	"brooch": [".....xx.....", "...xxalxx...", "..xalamlax..", ".xlammmaddx.", ".xlamamaddx.",
		"..xalalddx..", "...xxddxx...", ".....xx....."],
	"comb": ["............", ".xxxxxxxxxx.", "xallllammdmx", "xddddddddddx", ".xdxdxdxdxx.",
		".xdxdxdxdx..", "..x.x.x.x..."],
	"box": ["...xxxxxxxx.", "..xalallamx.", ".xamdmmddx..", "xxxxxxxxxx..", "xallaldddx..",
		"xamllmdddx..", "xddddddddx..", ".xxxxxxxx..."],
	"coin": ["....xxxxx...", "...xalalmx..", "..xalmmddmx.", "..xalamdddx.", "..xalmmdddx.",
		"...xdddddxx.", "....xxxxx..."],
	"vial": ["......xx....", ".....xalx...", ".....xmdx...", "....xalmdx..", "....xamddx..",
		"....xaldmx..", "....xadddx..", ".....xxxx..."],
	"flag": ["............", ".xxxxxxxxx..", ".xllaalmax..", ".xllalalax..", ".xldlalmxx..",
		".xaxxxxxx...", ".xax........", ".xax........", ".xxx........"],
	"fez": [".....xx.....", "....xalx....", "...xxxxxx...", "...xalldx...", "..xalmmddx..",
		"..xalmmddx..", "..xddddddx..", "...xxxxxx..."],
	"print": ["...xxxxxxxx.", "..xaaaaaamx.", "..xalmmalax.", "..xalmmlmdx.", "..xalalddax.",
		"..xaaddaaax.", "..xdddddddx.", "...xxxxxxx.."],
}

# Per-item palette gives objects with related shapes a different color and accent.
const ITEMS := {
	"Clay pot": ["pot", "#ad654e", "#dec09b"],
	"Copper bowl": ["bowl", "#ba7e55", "#edc58b"],
	"Glazed jug": ["jug", "#4c8974", "#92c7af"],
	"Brass candlestick": ["candle", "#ac833f", "#f9d687"],
	"Wool spool": ["spool", "#bd9279", "#f1c2a5"],
	"Amber beads": ["beads", "#c3893e", "#f4cd76"],
	"Brass compass": ["compass", "#ae8849", "#ddd19d"],
	"Pocket book": ["book", "#675146", "#e4ceaa"],
	"Spice tin": ["tin", "#688674", "#c8b381"],
	"Carved spoon": ["spoon", "#a67b4b", "#dcc795"],
	"Bundle of letters": ["letters", "#b3a183", "#f0d6a2"],
	"Embroidered pouch": ["pouch", "#a55068", "#e9b569"],
	"Perfume bottle": ["bottle", "#7e91aa", "#c4d1d9"],
	"Tin cup": ["cup", "#879291", "#d8d9c5"],
	"Painted plate": ["plate", "#b7a87e", "#ded7a8"],
	"Silver brooch": ["brooch", "#a3aeaa", "#e6ede2"],
	"Walnut comb": ["comb", "#936b49", "#c9a47c"],
	"Inlaid keepsake box": ["box", "#966b5f", "#dcb899"],
	"Old silver coin": ["coin", "#a6a39b", "#ece0bf"],
	"Blue glass vial": ["vial", "#427992", "#8cc1d3"],
	"Fildžan": ["cup", "#d2c6a7", "#71959b"],
	"Copper džezva": ["jug", "#bf805a", "#efc392"],
	"Republic of Bosnia and Herzegovina flag": ["flag", "#d9cba5", "#456a91"],
	"Fez": ["fez", "#ac5047", "#e48e67"],
	"Miljacka print": ["print", "#6c9ca4", "#ede0bc"],
	"Old Town rooftops print": ["print", "#c58360", "#efe2c7"],
	"Hills at dusk print": ["print", "#847697", "#f5cfad"],
	WALLET_CASH: ["coin", "#c09a54", "#f5da90"],
}
static var cached: Dictionary[String, Texture2D] = {}


static func texture_for(item: String) -> Texture2D:
	if item.is_empty():
		return null
	var tool := Tools.texture_for(item)
	if tool != null:
		return tool
	if cached.has(item):
		return cached[item]
	var design: Array = ITEMS.get(item, ["box", "#876650", "#d1b284"])
	var pixels: Array = SHAPES[design[0]]
	var tint := Color(design[1])
	var palette := {"x": Color("#261d1d"), "d": tint.darkened(.34),
		"m": tint, "l": tint.lightened(.28), "a": Color(design[2])}
	var width := 0
	for row: String in pixels:
		width = maxi(width, row.length())
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	var left := (16 - width) >> 1
	var top := (16 - pixels.size()) >> 1
	for y in pixels.size():
		var row: String = pixels[y]
		for x in row.length():
			if palette.has(row[x]):
				image.set_pixel(left + x, top + y, palette[row[x]])
	var texture := ImageTexture.create_from_image(image)
	cached[item] = texture
	return texture
