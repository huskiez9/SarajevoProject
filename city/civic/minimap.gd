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
const FRAME := Color("#332923")
const GOLD := Color("#ae8f58")
const PAPER := Color("#e0cfa7")
const MARKET_RED := Color("#ff4945")
const LOOT_GOLD := Color("#ffe16a")
const LOOT_RADIUS := 230.0
const COMPACT_LOOT_LIMIT := 6

var player: Node3D
var houses: Node
var expanded := false
var map_scale := 1.0
var map_display_font := MenuArt.display_font()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	get_viewport().size_changed.connect(_layout)
	_layout()


func set_map_scale(value: float) -> void:
	map_scale = value
	_layout()


func set_expanded(value: bool) -> void:
	expanded = value
	_layout()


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
		offset_top = 14.0
		offset_bottom = compact_size() + 44.0
	queue_redraw()


func _process(_delta: float) -> void:
	if is_visible_in_tree() and not expanded:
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
		draw_rect(shell, MenuArt.PANEL)
		draw_colored_polygon(PackedVector2Array([
			shell.position, shell.position + Vector2(157,0),
			shell.position + Vector2(136,34), shell.position + Vector2(0,34)
		]), MenuArt.ORANGE)
		if shell.size.y < 80.0:
			return
		box = Rect2(shell.position + Vector2(9, 38),
			(shell.size - Vector2(18, 67)).max(Vector2.ONE))
		draw_string(map_display_font, shell.position + Vector2(12, 25), "Sarajevo", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, MenuArt.INK)
		var close_text := "M / Esc  Close map"
		var close_width := FONT.get_string_size(close_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		if shell.size.x > close_width + 140:
			draw_string(FONT, Vector2(shell.end.x - close_width - 12, shell.position.y + 25),
				close_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)

	else:
		var side := compact_size()
		box = Rect2(Vector2(5, 5), Vector2(side, side))
		draw_rect(Rect2(Vector2.ZERO, size), FRAME)
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), GOLD, false)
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
	draw_texture_rect_region(MAP, box, source)
	var clip := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y),
		box.end, Vector2(box.position.x, box.end.y)])
	for club in CLUBS.AREAS.size():
		var tint: Color = CLUBS.COLORS[club]
		for area: Array in CLUBS.AREAS[club]:
			var polygon := PackedVector2Array()
			for point: Vector2 in area:
				polygon.append(_map_point(point, source, box))
			for cropped: PackedVector2Array in Geometry2D.intersect_polygons(polygon, clip):
				draw_colored_polygon(cropped, Color(tint, .40))
				cropped.append(cropped[0])
				draw_polyline(cropped, tint, 1.15)
	_draw_loot_overlay(box, source, world_position, clip)
	_draw_market_overlay(box, source, world_position)
	_draw_heist_target(box, source)
	var pin := _map_point(world_position, source, box).clamp(box.position + Vector2.ONE * 9, box.end - Vector2.ONE * 9)
	_draw_player(pin)
	draw_rect(box, GOLD, false)
	var north := Vector2(box.end.x - 11, box.position.y + 11)
	draw_circle(north, 8, PAPER)
	draw_string(FONT, north + Vector2(-3, 3), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, FRAME)


func _draw_heist_target(box: Rect2, source: Rect2) -> void:
	if not is_instance_valid(houses):
		return
	var job: Dictionary = houses.next_target()
	if job.is_empty() or (not expanded and job.index > 0):
		return
	var starter: bool = job.index == 0
	var raw := _map_point(job.point, source, box)
	var padding := Vector2.ONE * (19 if expanded else 13)
	var target := raw.clamp(box.position + padding, box.end - padding)
	var tint := MenuArt.ORANGE if starter else MenuArt.ICE_BLUE
	var radius := 8.0 if expanded else 5.5
	if starter:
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
	elif starter:
		draw_circle(target, 2.7, MenuArt.INK, true, -1.0, true)
	if not expanded:
		return
	var heading: String = "START HERE  ·  1/10  " + job.name if starter else "%d/10  ·  %s" % [job.index + 1, job.name]
	if box.size.x > 420:
		draw_string(FONT, box.position + Vector2(155, -13), heading + "  ·  Night",
			HORIZONTAL_ALIGNMENT_LEFT, maxf(0.0, box.size.x - 315.0), 13, tint)
	if starter:
		var distance := Vector2(player.global_position.x, player.global_position.z).distance_to(job.point)
		var guide := "After dark  ·  Bring a lockpick"
		if not raw.is_equal_approx(target):
			guide = "%.1f km  ·  After dark" % (distance / 1000.0)
		var label_width := 246.0
		var origin := (target + Vector2(19, -24)).clamp(
			box.position + Vector2(7, 7), box.end - Vector2(label_width + 7, 49))
		if (Rect2(origin, Vector2(label_width, 42)).grow(10.0)).has_point(target):
			origin.x = maxf(box.position.x + 7, target.x - label_width - 19)
		draw_line(target, Vector2(clampf(target.x, origin.x, origin.x + label_width), origin.y + 21.0), tint, 2.0, true)
		draw_rect(Rect2(origin, Vector2(label_width, 42)), MenuArt.INK)
		draw_rect(Rect2(origin, Vector2(3, 42)), tint)
		draw_string(FONT, origin + Vector2(10, 16), "FIRST HEIST  ·  " + job.name,
			HORIZONTAL_ALIGNMENT_LEFT, label_width - 16, 12, MenuArt.PAPER)
		draw_string(FONT, origin + Vector2(10, 32), guide,
			HORIZONTAL_ALIGNMENT_LEFT, label_width - 16, 11, tint)


func _draw_loot_overlay(box: Rect2, source: Rect2, here: Vector2, clip: PackedVector2Array) -> void:
	if not is_instance_valid(houses):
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
				draw_line(a, b, Color("#574023"), 3.0, true)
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
	if is_finite(distance) and not inner.has_point(closest):
		var edge := closest.clamp(inner.position, inner.end)
		_draw_market_marker(edge)


func _draw_market_marker(at: Vector2) -> void:
	draw_circle(at, 6.5, FRAME, true, -1.0, true)
	draw_arc(at, 4.8, 0, TAU, 24, MARKET_RED, 2.1, true)
	draw_circle(at, 1.5, MARKET_RED, true, -1.0, true)


func _draw_house_marker(at: Vector2) -> void:
	var radius := 5.3 if expanded else 4.4
	var shape := PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0),
		at + Vector2(0, radius), at + Vector2(-radius, 0)])
	draw_colored_polygon(shape, LOOT_GOLD)
	shape.append(shape[0])
	draw_polyline(shape, Color("#513017"), 1.6, true)


func _map_point(world: Vector2, source: Rect2, box: Rect2) -> Vector2:
	var pixel := (world + WORLD_ORIGIN) / METERS_PER_PIXEL
	return box.position + (pixel - source.position) / source.size * box.size


func _draw_player(pin: Vector2) -> void:
	var heading := -player.global_basis.z
	var forward := Vector2(heading.x, heading.z).normalized()
	var side := forward.orthogonal()
	var marker_scale := 1.45 if expanded else 1.0
	if expanded:
		draw_circle(pin, 11.0, Color("#4c382cae"))
	var arrow := PackedVector2Array([pin + forward * 8 * marker_scale,
		pin + (-forward + side) * 4 * marker_scale,
		pin - forward * 1.5 * marker_scale,
		pin + (-forward - side) * 4 * marker_scale])
	draw_colored_polygon(arrow, Color("#fff0cd"))
	arrow.append(arrow[0])
	draw_polyline(arrow, Color("#202728"), 1.2)


func _draw_legend(box: Rect2) -> void:
	if box.size.x < 148.0:
		return
	for i in CLUBS.NAMES.size():
		var x := box.position.x + 4.0 + i * 76.0
		draw_rect(Rect2(x, box.end.y + 8, 7, 7), CLUBS.COLORS[i])
		draw_string(FONT, Vector2(x + 11, box.end.y + 16), CLUBS.MAP_LABELS[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
	if expanded and box.size.x > 390.0:
		var night: bool = is_instance_valid(houses) and houses.atmosphere.is_night()
		var legend := "Black market  ·  Trams closed" if night else "Lootable home · %d m search radius" % roundi(LOOT_RADIUS)
		var width := FONT.get_string_size(legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var position := Vector2(box.end.x - width - 9, box.end.y + 16)
		if night:
			_draw_market_marker(position + Vector2(-12, -4))
			var score := "Tonight %d KM  ·  Last night %d KM" % [
				houses.inventory.score_for_night(houses.atmosphere.day_number), houses.inventory.target_for_night(houses.atmosphere.day_number)]
			var score_width := FONT.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var score_x := box.get_center().x - score_width * .5
			if score_x > box.position.x + 155 and score_x + score_width < position.x - 20:
				draw_string(FONT, Vector2(score_x, position.y), score, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
		else:
			_draw_house_marker(position + Vector2(-12, -4))
		draw_string(FONT, position, legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
