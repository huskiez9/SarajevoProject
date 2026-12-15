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


static func interface_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Avenir Next Condensed", "Trebuchet MS", "Liberation Sans", "DejaVu Sans"])
	font.font_weight = 600
	return font


static func draw_dark_panel(surface: CanvasItem, bounds: Vector2) -> void:
	var upper := INK.lerp(PANEL, .30)
	var lower := INK.darkened(.29)
	surface.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(bounds.x, 0), bounds, Vector2(0, bounds.y)]),
		PackedColorArray([upper, upper, lower, lower]))
