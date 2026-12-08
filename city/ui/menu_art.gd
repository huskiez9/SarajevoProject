extends RefCounted

const INK := Color("#152541")
const PANEL := Color("#243e63")
const PAPER := Color("#f6f2e9")
const BRASS := Color("#ffc07f")
const EDGE := Color("#6c90b3")
const ORANGE := Color("#e86824")
const ICE_BLUE := Color("#96d7f3")


static func display_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Times New Roman"])
	font.font_weight = 700
	return font
