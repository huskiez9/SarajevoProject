extends Control

const CLUBS := preload("res://city/civic/clubs.gd")
const MenuArt := preload("res://city/ui/menu_art.gd")
const MAP := preload("res://city/minimap.png")
const FONT := preload("res://city/civic/street_font.tres")
const WORLD_ORIGIN := Vector2(15360, 9216)
const METERS_PER_PIXEL := 6.0
const COMPACT_WIDTH_METERS := 490.0
const EXPANDED_WIDTH_METERS := 6200.0
const BASE_SIZE := 174.0
const FRAME := MenuArt.INK
const GOLD := MenuArt.BRASS
const PAPER := MenuArt.PAPER
const MARKET_RED := MenuArt.WARNING
const LOOT_GOLD := MenuArt.BRASS
const LOOT_RADIUS := 230.0
const COMPACT_LOOT_LIMIT := 6
const MAP_CREDIT := "© OpenStreetMap contributors · Modified Copernicus DEM GLO-30"

var player: Node3D
var houses: Node
var deliveries: Node
var expanded := false
var map_scale := 1.0
var scorebar_bottom := 0.0
var redraw_wait := 0.0
var map_display_font := MenuArt.display_font()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	get_viewport().size_changed.connect(_layout)
	_layout()


func set_map_scale(value: float) -> void:
	map_scale = value
	_layout()


func set_expanded(value: bool) -> void:
	expanded = value
	_layout()


func reserve_scorebar(bounds: Rect2) -> bool:
	var left := get_viewport_rect().size.x - compact_size() - 26.0
	var next_bottom := bounds.end.y + 8.0 if bounds.has_area() and bounds.end.x > left - 8.0 else 0.0
	if is_equal_approx(next_bottom, scorebar_bottom):
		return false
	scorebar_bottom = next_bottom
	_layout()
	return true


func compact_size() -> float:
	var viewport_size := get_viewport_rect().size
	return minf(BASE_SIZE * map_scale, minf(viewport_size.x * .44, viewport_size.y * .58))


func _layout() -> void:
	if expanded:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -compact_size() - 26.0
		offset_right = -16.0
		offset_top = maxf(14.0, scorebar_bottom)
		offset_bottom = offset_top + compact_size() + 30.0
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	redraw_wait -= delta
	if redraw_wait <= 0.0:
		redraw_wait = 1.0 / (12.0 if expanded else 24.0)
		queue_redraw()


func expanded_margin() -> Vector2:
	var viewport := get_viewport_rect().size
	return Vector2(clampf(viewport.x * .065, 12.0, 100.0), clampf(viewport.y * .065, 12.0, 74.0))


func _draw() -> void:
	if not is_instance_valid(player) or size.x < 2.0 or size.y < 2.0:
		return
	var world_position := Vector2(player.global_position.x, player.global_position.z)
	var box: Rect2
	if expanded:
		var margin := expanded_margin()
		var shell := Rect2(margin, (size - margin * 2.0).max(Vector2(1.0, 1.0)))
		draw_rect(Rect2(Vector2.ZERO, size), MenuArt.INK)
		MenuArt.draw_plate(self, shell)
		draw_colored_polygon(PackedVector2Array([
			shell.position, shell.position + Vector2(157,0),
			shell.position + Vector2(136,34), shell.position + Vector2(0,34)
		]), MenuArt.INK)
		var credit_size := 11
		var credit_width := FONT.get_string_size(MAP_CREDIT, HORIZONTAL_ALIGNMENT_LEFT, -1, credit_size).x
		if credit_width > shell.size.x:
			credit_size = maxi(8, floori(credit_size * shell.size.x / credit_width))
		draw_string(FONT, Vector2(shell.position.x, size.y - maxf(3.0, margin.y * .20)),
			MAP_CREDIT, HORIZONTAL_ALIGNMENT_LEFT, shell.size.x, credit_size, MenuArt.ICE_BLUE)
		if shell.size.y < 80.0 or shell.size.x < 50.0:
			return
		box = Rect2(shell.position + Vector2(9, 38),
			(shell.size - Vector2(18, 67)).max(Vector2.ONE))
		draw_string(map_display_font, shell.position + Vector2(12, 25), "Sarajevo", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, MenuArt.PAPER)
		var close_text := "M / Esc  Close map"
		var close_width := FONT.get_string_size(close_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		if shell.size.x > close_width + 140:
			draw_string(FONT, Vector2(shell.end.x - close_width - 12, shell.position.y + 25),
				close_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)

	else:
		var side := compact_size()
		box = Rect2(Vector2(5, 5), Vector2(side, side))
		MenuArt.draw_plate(self, Rect2(Vector2.ZERO, size))
	_draw_landscape(box, world_position)
	_draw_legend(box)


func _draw_landscape(box: Rect2, world_position: Vector2) -> void:
	var atlas_size := MAP.get_size()
	var pixel_width := (EXPANDED_WIDTH_METERS if expanded else COMPACT_WIDTH_METERS) / METERS_PER_PIXEL
	var source_size := Vector2(pixel_width, pixel_width * box.size.y / box.size.x)
	source_size *= minf(1.0, minf(atlas_size.x / source_size.x, atlas_size.y / source_size.y))
	var center := (world_position + WORLD_ORIGIN) / METERS_PER_PIXEL
	var source_origin := (center - source_size * .5).clamp(Vector2.ZERO, atlas_size - source_size)
	var source := Rect2(source_origin, source_size)
	draw_rect(box, PAPER)
	draw_texture_rect_region(MAP, box, source, Color("#d1d3c9"))
	var clip := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y),
		box.end, Vector2(box.position.x, box.end.y)])
	for club in CLUBS.AREAS.size():
		var tint: Color = CLUBS.COLORS[club]
		for area: Array in CLUBS.AREAS[club]:
			var polygon := PackedVector2Array()
			for point: Vector2 in area:
				polygon.append(_map_point(point, source, box))
			for cropped: PackedVector2Array in Geometry2D.intersect_polygons(polygon, clip):
				var uv := PackedVector2Array()
				for pixel: Vector2 in cropped:
					uv.append((source.position + (pixel - box.position) / box.size * source.size) / 80.0)
				draw_colored_polygon(cropped, Color(tint, .22))
				draw_polygon(cropped, PackedColorArray([Color(tint.lightened(.45), .61)]), uv, MenuArt.STEEL)
				cropped.append(cropped[0])
				draw_polyline(cropped, tint, 1.15)
	_draw_loot_overlay(box, source, world_position, clip)
	_draw_market_overlay(box, source, world_position)
	_draw_civic_targets(box, source)
	_draw_heist_target(box, source)
	var pin := _map_point(world_position, source, box).clamp(box.position + Vector2.ONE * 9, box.end - Vector2.ONE * 9)
	_draw_player(pin)
	draw_rect(box, GOLD, false)
	if expanded and box.size.x >= 280.0 and not CLUBS.district_at(world_position).is_empty():
		var caption := "THIEVES ACTIVE DAY AND NIGHT"
		var width := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var plaque := Rect2(box.position + Vector2(9, 9), Vector2(width + 18.0, 22.0))
		MenuArt.draw_plate(self, plaque)
		draw_string(FONT, plaque.position + Vector2(9, 15), caption, HORIZONTAL_ALIGNMENT_LEFT,
			-1.0, 11, MenuArt.WARNING)
	var north := Vector2(box.end.x - 11, box.position.y + 11)
	MenuArt.draw_plate(self, Rect2(north - Vector2.ONE * 8, Vector2.ONE * 16))
	draw_string(FONT, north + Vector2(-3, 3), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)


func _draw_civic_targets(box: Rect2, source: Rect2) -> void:
	if not is_instance_valid(deliveries):
		return
	var inset := box.grow(-10)
	var nearest := Vector2.ZERO
	var distance := INF
	var here := Vector2(player.global_position.x, player.global_position.z)
	for point: Vector2 in deliveries.map_positions():
		var pin := _map_point(point, source, box)
		if inset.has_point(pin):
			_draw_courier_marker(pin)
		var candidate := here.distance_squared_to(point)
		if candidate < distance:
			distance = candidate
			nearest = pin
	if is_finite(distance) and not inset.has_point(nearest):
		var edge := nearest.clamp(inset.position, inset.end)
		_draw_courier_marker(edge)
		var toward := edge.direction_to(nearest)
		var wing := toward.orthogonal() * 3.0
		var base := edge + toward * 5.0
		draw_colored_polygon(PackedVector2Array([base + toward * 6.0, base + wing, base - wing]), MenuArt.BRASS)


func _draw_courier_marker(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2.ONE * 6, Vector2.ONE * 12), MenuArt.INK)
	draw_rect(Rect2(at - Vector2.ONE * 4, Vector2.ONE * 8), MenuArt.BRASS)
	draw_line(at + Vector2(-3, -1), at + Vector2(3, -1), MenuArt.INK, 1.0)


func _draw_heist_target(box: Rect2, source: Rect2) -> void:
	if not is_instance_valid(houses):
		return
	var job: Dictionary = houses.next_target()
	if job.is_empty():
		return
	var starter: bool = job.index == 0
	var raw := _map_point(job.point, source, box)
	var padding := Vector2.ONE * (26 if expanded else 16)
	var target := raw.clamp(box.position + padding, box.end - padding)
	var tint := MenuArt.ORANGE if starter else MenuArt.ICE_BLUE
	var radius := 13.0 if expanded else 7.5
	if expanded:
		var pulse := fmod(Time.get_ticks_msec() / 1000.0, 1.4) / 1.4
		draw_arc(target, radius + 3.0 + pulse * 11.0, 0, TAU, 32,
			Color(tint, 1.0 - pulse * .8), 2.2, true)
	draw_circle(target, radius + 2.0, MenuArt.INK, true, -1.0, true)
	draw_circle(target, radius, tint, true, -1.0, true)
	if not raw.is_equal_approx(target):
		var forward := target.direction_to(raw)
		var across := forward.orthogonal() * 4.0
		var tip := target + forward * (radius + 6.0)
		draw_colored_polygon(PackedVector2Array([tip, tip - forward * 8.0 + across, tip - forward * 8.0 - across]), tint)
	var number := str(int(job.index) + 1)
	var number_size := 14 if expanded else 10
	var number_width := FONT.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
	draw_string(FONT, target + Vector2(-number_width * .5, number_size * .33), number,
		HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, MenuArt.INK)
	if not expanded:
		return
	var heading: String = "START HERE  ·  1/10  " + job.name if starter else "NEXT HEIST  ·  %d/10  %s" % [job.index + 1, job.name]
	if box.size.x > 420:
		draw_string(FONT, box.position + Vector2(155, -13), heading,
			HORIZONTAL_ALIGNMENT_LEFT, maxf(0.0, box.size.x - 315.0), 13, tint)
	if box.size.x >= 200.0:
		var distance := Vector2(player.global_position.x, player.global_position.z).distance_to(job.point)
		var detail := "After dark"
		if houses.next_entrance_scouted():
			detail = "Scouted · Faster lock tonight"
		elif houses.atmosphere.is_mist():
			detail = "B at entrance · Scout while mist lasts"
		var guide := detail if raw.is_equal_approx(target) else "%.1f km  ·  %s" % [distance / 1000.0, detail]
		var label_width := minf(285.0, box.size.x - 22.0)
		var origin := (target + Vector2(24, -24)).clamp(
			box.position + Vector2(7, 7), box.end - Vector2(label_width + 7, 49))
		var player_point := _map_point(Vector2(player.global_position.x, player.global_position.z), source, box)
		var label_bounds := Rect2(origin, Vector2(label_width, 42)).grow(10.0)
		if label_bounds.has_point(target) or label_bounds.has_point(player_point):
			origin.x = maxf(box.position.x + 7, target.x - label_width - 24)
		draw_line(target, Vector2(clampf(target.x, origin.x, origin.x + label_width), origin.y + 21.0), tint, 2.0, true)
		MenuArt.draw_plate(self, Rect2(origin, Vector2(label_width, 42)))
		draw_rect(Rect2(origin, Vector2(3, 42)), tint)
		draw_string(FONT, origin + Vector2(10, 16), ("FIRST HEIST  ·  " if starter else "NEXT HEIST  ·  ") + job.name,
			HORIZONTAL_ALIGNMENT_LEFT, label_width - 16, 12, MenuArt.PAPER)
		draw_string(FONT, origin + Vector2(10, 32), guide,
			HORIZONTAL_ALIGNMENT_LEFT, label_width - 16, 11, tint)


func _draw_loot_overlay(box: Rect2, source: Rect2, here: Vector2, clip: PackedVector2Array) -> void:
	if not is_instance_valid(houses) or not houses.atmosphere.is_night():
		return
	if expanded:
		var boundary := PackedVector2Array()
		for index in 64:
			var angle := TAU * float(index) / 64.0
			var offset := Vector2(cos(angle), sin(angle)) * LOOT_RADIUS
			boundary.append(_map_point(here + offset, source, box))
		for region: PackedVector2Array in Geometry2D.intersect_polygons(boundary, clip):
			draw_colored_polygon(region, Color(LOOT_GOLD, .15))
		var inner := box.grow(-1.0)
		for index in range(0, boundary.size(), 2):
			var a := boundary[index]
			var b := boundary[index + 1]
			if inner.has_point(a) and inner.has_point(b):
				draw_line(a, b, MenuArt.INK, 3.0, true)
				draw_line(a, b, LOOT_GOLD, 1.5, true)

	var points: PackedVector2Array = houses.lootable_positions(here, LOOT_RADIUS,
		-1 if expanded else COMPACT_LOOT_LIMIT)
	for world: Vector2 in points:
		var point := _map_point(world, source, box)
		if box.grow(-7.0).has_point(point):
			_draw_house_marker(point)


func _draw_market_overlay(box: Rect2, source: Rect2, here: Vector2) -> void:
	if not is_instance_valid(houses):
		return
	var inner := box.grow(-9)
	var closest := Vector2.ZERO
	var distance := INF
	for world in houses.market_positions():
		var point := _map_point(world, source, box)
		if inner.has_point(point):
			_draw_market_marker(point)
		var candidate: float = here.distance_to(world)
		if candidate < distance:
			distance = candidate
			closest = point
	if not is_finite(distance):
		return
	var edge := closest.clamp(inner.position, inner.end)
	if not inner.has_point(closest):
		_draw_market_marker(edge)
	if houses.inventory.stolen.is_empty():
		return
	draw_arc(edge, 9.0, 0, TAU, 24, MenuArt.BRASS, 1.25, true)
	var label := "Fence  %d m" % roundi(distance)
	var label_width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if box.size.x < label_width + 38.0:
		return
	var area := Rect2(box.position + Vector2(4, 4), Vector2(label_width + 12.0, 18))
	MenuArt.draw_plate(self, area)
	draw_string(FONT, area.position + Vector2(6, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)


func _draw_market_marker(at: Vector2) -> void:
	MenuArt.draw_plate(self, Rect2(at - Vector2.ONE * 7.0, Vector2.ONE * 14.0))
	draw_arc(at, 4.8, 0, TAU, 24, MARKET_RED, 2.1, true)
	draw_circle(at, 1.5, MARKET_RED, true, -1.0, true)


func _draw_house_marker(at: Vector2) -> void:
	var radius := 5.3 if expanded else 4.4
	var shape := PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0),
		at + Vector2(0, radius), at + Vector2(-radius, 0)])
	draw_colored_polygon(shape, LOOT_GOLD)
	shape.append(shape[0])
	draw_polyline(shape, MenuArt.INK, 1.6, true)


func _map_point(world: Vector2, source: Rect2, box: Rect2) -> Vector2:
	var pixel := (world + WORLD_ORIGIN) / METERS_PER_PIXEL
	return box.position + (pixel - source.position) / source.size * box.size


func _draw_player(pin: Vector2) -> void:
	var heading := -player.global_basis.z
	var forward := Vector2(heading.x, heading.z).normalized()
	var side := forward.orthogonal()
	var marker_scale := 1.45 if expanded else 1.0
	if expanded:
		draw_circle(pin, 11.0, Color(MenuArt.INK, .68))
	var arrow := PackedVector2Array([pin + forward * 8 * marker_scale,
		pin + (-forward + side) * 4 * marker_scale,
		pin - forward * 1.5 * marker_scale,
		pin + (-forward - side) * 4 * marker_scale])
	draw_colored_polygon(arrow, MenuArt.PAPER)
	arrow.append(arrow[0])
	draw_polyline(arrow, MenuArt.INK, 1.2)


func _draw_legend(box: Rect2) -> void:
	if box.size.x < 148.0:
		return
	for i in CLUBS.NAMES.size():
		var x := box.position.x + 4.0 + i * 76.0
		draw_texture_rect(MenuArt.STEEL, Rect2(x, box.end.y + 8, 7, 7), false, CLUBS.COLORS[i].lightened(.45))
		draw_string(FONT, Vector2(x + 11, box.end.y + 16), CLUBS.MAP_LABELS[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
	if not expanded or box.size.x <= 390.0 or not is_instance_valid(houses):
		return
	var atmosphere = houses.atmosphere
	if atmosphere.is_night():
		var market_x := _draw_legend_entry(box.end.x - 9, box.end.y + 16, "Black market", _draw_market_marker)
		var home_x := _draw_legend_entry(market_x - 18, box.end.y + 16, "Lootable home", _draw_house_marker)
		var score := "Tonight %d KM  ·  Best %d KM" % [
			houses.inventory.score_for_night(atmosphere.day_number), houses.inventory.best_night_score]
		var score_width := FONT.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var left := box.position.x + 153.0
		var right := home_x - 13.0
		if score_width <= right - left:
			var score_x := (left + right - score_width) * .5
			draw_string(FONT, Vector2(score_x, box.end.y + 16), score, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
	elif atmosphere.is_mist():
		var caption := "Mist · Nightfall in %ds" % maxi(0, ceili(atmosphere.NIGHT_START - atmosphere.elapsed))
		draw_string(FONT, Vector2(box.end.x - 230, box.end.y + 16), caption,
			HORIZONTAL_ALIGNMENT_RIGHT, 221, 11, PAPER)
	else:
		_draw_legend_entry(box.end.x - 9, box.end.y + 16, "Day courier", _draw_courier_marker)


func _draw_legend_entry(right: float, baseline: float, caption: String, marker: Callable) -> float:
	var width := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var x := right - width
	marker.call(Vector2(x - 11.0, baseline - 4.0))
	draw_string(FONT, Vector2(x, baseline), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
	return x - 17.0
