extends RefCounted

const INK := Color("#121619")
const PANEL := Color("#292e31")
const STAMP_INK := Color("#f0deca")
const STAMP_SHADER := preload("res://city/ui/worn_lettering.gdshader")
const PAPER := Color("#e6e3d9")
const BRASS := Color("#c48375")
const EDGE := Color("#687473")
const ORANGE := Color("#a15048")
const ICE_BLUE := Color("#a3b4ad")


const GLASS := Color("#111519ee")
const WARNING := Color("#d0766b")
const STEEL := preload("res://city/ui/menu_steel.png")
const STEEL_FRAME := preload("res://city/ui/menu_steel_frame.png")
const STEEL_NORMAL := Color("#b8aeaa")
const STEEL_HOVER := Color("#f6d3bf")
const STEEL_PRESSED := Color("#de9d86")
const GRAIN := preload("res://city/ui/menu_grain.png")


static func worn_lettering() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = STAMP_SHADER
	material.set_shader_parameter("steel", STEEL)
	return material


static func display_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial Black", "DejaVu Sans", "Liberation Sans", "Avenir Next Condensed"])
	font.font_weight = 900
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	return font


static func interface_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Menlo", "Consolas", "Liberation Mono", "DejaVu Sans Mono"])
	font.font_weight = 500
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	return font


static func draw_dark_panel(surface: CanvasItem, bounds: Vector2) -> void:
	var area := Rect2(Vector2.ZERO, bounds)
	surface.draw_rect(area, INK)
	surface.draw_texture_rect(STEEL, area, false, Color("#a39791"))


static func draw_steel_wedge(surface: CanvasItem, top: Vector2, bottom: Vector2) -> void:
	var width := maxf(top.x, bottom.x)
	if width <= 0.0:
		return
	surface.draw_polygon(
		PackedVector2Array([Vector2.ZERO, top, bottom, Vector2(0, bottom.y)]),
		PackedColorArray([Color("#c5b6ad")]),
		PackedVector2Array([Vector2.ZERO, Vector2(top.x / width, 0),
			Vector2(bottom.x / width, 1), Vector2(0, 1)]), STEEL)


static func draw_travel_strip(surface: CanvasItem, corners: PackedVector2Array) -> void:
	var uv := PackedVector2Array([Vector2(0, .04), Vector2(1, .04), Vector2(1, .34), Vector2(0, .34)])
	surface.draw_polygon(corners, PackedColorArray([Color("#d9b49f")]), uv, STEEL)
	surface.draw_line(corners[0], corners[1], Color(BRASS, .56), 1.0)
	surface.draw_line(corners[3], corners[2], Color(BRASS, .36), 1.0)


static func steel_frame(tint := Color.WHITE, panel := false) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = STEEL if panel else STEEL_FRAME
	style.modulate_color = tint
	if not panel:
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_texture_margin(side, 6)
		style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return style


static func draw_grain(surface: CanvasItem, area: Rect2, opacity: float) -> void:
	surface.draw_texture_rect(GRAIN, area, true, Color(1, 1, 1, opacity))


static func frame(fill: Color, edge: Color, border := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	return style


static func draw_plate(surface: CanvasItem, area: Rect2, opacity := 1.0, active := false) -> void:
	surface.draw_rect(area, Color(GLASS, GLASS.a * opacity))
	var source_size := STEEL.get_size()
	var aspect := area.size.x / maxf(1.0, area.size.y)
	var crop := Vector2(minf(source_size.x, source_size.y * aspect),
		minf(source_size.y, source_size.x / maxf(.01, aspect)))
	surface.draw_texture_rect_region(STEEL, area, Rect2((source_size - crop) * .5, crop),
		Color(.90, .78, .72, opacity))
	surface.draw_rect(area, Color(BRASS, .31 * opacity), false)
	if active:
		surface.draw_rect(Rect2(area.position, Vector2(2, area.size.y)), Color(BRASS, opacity))


static func control_icon(fill: Color, chevron := false) -> ImageTexture:
	var image := Image.create_empty(13, 13, false, Image.FORMAT_RGBA8)
	if chevron:
		for row in 4:
			image.fill_rect(Rect2i(3 + row, 4 + row, 7 - row * 2, 1), fill)
	else:
		image.fill_rect(Rect2i(2, 1, 9, 11), INK)
		image.fill_rect(Rect2i(3, 2, 7, 9), fill)
	return ImageTexture.create_from_image(image)
