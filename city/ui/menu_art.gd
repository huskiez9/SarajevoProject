extends RefCounted

const INK := Color("#20282c")
const PANEL := Color("#354145")
const PAPER := Color("#ebe1cb")
const BRASS := Color("#d2af7d")
const EDGE := Color("#707f7d")
const ORANGE := Color("#be7a4e")
const ICE_BLUE := Color("#adbcb2")


static func display_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Baskerville", "Georgia", "Liberation Serif", "DejaVu Serif"])
	font.font_weight = 700
	return font
