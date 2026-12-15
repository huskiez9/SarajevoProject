extends RefCounted

const BASE := preload("res://city/civic/pedestrians.png")
const CANVAS := preload("res://city/civic/backpack_canvas.png")
const FRAME_SIZE := Vector2i(112, 192)
const FACINGS := 4
const FIRST_STYLE := 6
const STYLES := 3
const BAG_COLORS := {
	6: Vector2i(24, 22),
	7: Vector2i(37, 55),
	8: Vector2i(24, 35),
}

static var finished: Texture2D


static func texture() -> Texture2D:
	if finished != null:
		return finished
	var atlas := BASE.get_image()
	var fabric := CANVAS.get_image()
	if atlas.is_compressed() and atlas.decompress() != OK:
		return BASE
	if fabric.is_compressed() and fabric.decompress() != OK:
		return BASE
	atlas = atlas.get_region(Rect2i(0, FIRST_STYLE * FACINGS * FRAME_SIZE.y,
		atlas.get_width(), STYLES * FACINGS * FRAME_SIZE.y))
	fabric.resize(40, 40, Image.INTERPOLATE_LANCZOS)
	var fabric_size := fabric.get_size()
	for style: int in BAG_COLORS:
		var dye: Vector2i = BAG_COLORS[style]
		for facing in FACINGS:
			var origin_y := ((style - FIRST_STYLE) * FACINGS + facing) * FRAME_SIZE.y
			var low := 62 if style != 8 else 59
			var high := 113 if style != 8 else 136
			for y in range(low, high):
				for x in atlas.get_width():
					var color := atlas.get_pixel(x, origin_y + y)
					if color.a < .92 or not _is_bag_dye(color, dye):
						continue
					var local_x := x % FRAME_SIZE.x
					var sample := fabric.get_pixel(posmod(local_x * 2, fabric_size.x), posmod(y * 2, fabric_size.y))
					var tooth := sample.get_luminance()
					var weave := 1.03 + (tooth - .45) * .65
					var seam := 1.0
					if style != 8 and facing != 2 and y in [96, 97, 104]:
						seam = .88 if y == 97 else 1.07
					var dyed := Color(color.r * .96, color.g * 1.01, color.b * 1.04, color.a)
					atlas.set_pixel(x, origin_y + y, Color(dyed.r * weave * seam,
						dyed.g * weave * seam, dyed.b * weave * seam, color.a))
	atlas.generate_mipmaps()
	finished = ImageTexture.create_from_image(atlas)
	return finished


static func _is_bag_dye(color: Color, dye: Vector2i) -> bool:
	var red_green := (color.r - color.g) * 255.0
	var green_blue := (color.g - color.b) * 255.0
	return absf(red_green - dye.x) <= 3.0 and absf(green_blue - dye.y) <= 5.0
