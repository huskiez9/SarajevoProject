extends RefCounted

const FLASHLIGHT := "Flashlight"
const GRAPPLE := "Grappling hook"
const LOCKPICK := "Lockpick"
const START_TOOLS := [FLASHLIGHT, GRAPPLE, LOCKPICK]
const PALETTE := {
	"X": Color("#221d1c"), "m": Color("#56565c"), "s": Color("#8e9699"),
	"a": Color("#dadacf"), "g": Color("#a77b4a"), "l": Color("#f4db88"),
	"r": Color("#674530"), "t": Color("#b69664"), "G": Color("#535c43"),
}
const PIXELS := {
	FLASHLIGHT: [
		"................", "................", "..XXXX..........", ".XammsX.........",
		".XlmssgXXXXXXX..", ".XlmsaXsssgmmX..", ".XlmaXassssgmX..", ".XlmaXsggmGgmX..",
		".XlmmXmrrmGgmX..", ".XlmmsXmmmmmmX..", ".XlmmgXXXXXXX...", ".XammsX.........",
		"..XXXX..........", "................", "................", "................",
	],
	GRAPPLE: [
		".......XX.......", "......XasX......", "...XX..XsX..XX..", "..XasX.XsX.XsaX.",
		"..XsX..XsX..XsX.", "..XssXXXsXXXssX.", "...XsssssssssX..", "....XXXsXXXX....",
		"......XgX.......", "......XtX.......", ".....XtrgX......", "....XgtrgX......",
		"....XgtrgX......", ".....XXXX.......", "................", "................",
	],
	LOCKPICK: [
		"................", "................", "..........XXXX..", ".........XassX..",
		"........XsXXX...", ".......XsX......", "......XsX.......", ".....XsX........",
		"....XsX.........", "...XgX..........", "..XgtX..........", ".XgtX...........",
		".XgX............", "..X.............", "................", "................",
	],
}
static var textures: Dictionary[String, Texture2D] = {}


static func texture_for(item: String) -> Texture2D:
	if not PIXELS.has(item):
		return null
	if textures.has(item):
		return textures[item]
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	var rows: Array = PIXELS[item]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var pixel: String = row[x]
			if PALETTE.has(pixel):
				image.set_pixel(x, y, PALETTE[pixel])
	var texture := ImageTexture.create_from_image(image)
	textures[item] = texture
	return texture
