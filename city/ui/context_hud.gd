extends Control

const FONT := preload("res://city/civic/street_font.tres")
const MenuArt := preload("res://city/ui/menu_art.gd")
const PAPER := MenuArt.PAPER
const BLOOD_EDGE := preload("res://city/ui/blood_edge.png")

var hud_scale := 1.0
var preview := false
var minimap_bounds := Rect2()
var action := ""
var notice := ""
var notice_time := 0.0
var location := ""
var aiming := false
var exposure := -1
var mist_cover := false
var suspicion := 0.0
var phase := ""
var phase_seconds := -1
var lock_progress := 0.0
var night_haul := 0
var last_haul := 0
var best_haul := 0
var score_opacity := 0.0
var score_font := MenuArt.display_font()
var wanted := 0
var officer_hits := 0
var blood := 0.0
var gun_status := ""


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if notice_time > 0.0:
		notice_time = maxf(notice_time - delta, 0.0)
		queue_redraw()


func set_wanted(level: int, hits: int, damage: float, weapon_status: String) -> void:
	if wanted == level and officer_hits == hits and is_equal_approx(blood, damage) and gun_status == weapon_status:
		return
	wanted = level
	officer_hits = hits
	blood = damage
	gun_status = weapon_status
	queue_redraw()


func set_night_score(haul: int, previous: int, record: int, opacity: float) -> void:
	if haul != night_haul or previous != last_haul or record != best_haul or not is_equal_approx(opacity, score_opacity):
		night_haul = haul
		last_haul = previous
		best_haul = record
		score_opacity = opacity
		queue_redraw()


func scorebar_bounds() -> Rect2:
	if preview or score_opacity <= 0.0:
		return Rect2()
	var scale_factor := _score_scale()
	var width := minf(418.0 * scale_factor, maxf(1.0, size.x - 28.0))
	# Keep the clock clear of the centered plate in narrow windows.
	var y := 14.0 if (size.x - width) * .5 >= 160.0 * hud_scale else 20.0 + 23.0 * hud_scale
	return Rect2(Vector2(roundf((size.x - width) * .5), roundf(y)), Vector2(width, roundf(65.0 * scale_factor)))


func set_minimap_bounds(bounds: Rect2) -> void:
	minimap_bounds = bounds
	queue_redraw()


func _score_scale() -> float:
	return clampf(hud_scale, .8, 1.3)


func set_phase(label: String, seconds: int, picking: float) -> void:
	var progress := roundf(picking * 32.0) / 32.0
	if label != phase or seconds != phase_seconds or progress != lock_progress:
		phase = label
		phase_seconds = seconds
		lock_progress = progress
		queue_redraw()


func set_action(value: String) -> void:
	if value != action:
		action = value
		queue_redraw()


func set_stealth_status(light: int, in_mist: bool, alert: float) -> void:
	var stepped_alert := roundf(alert * 24.0) / 24.0
	if light != exposure or in_mist != mist_cover or stepped_alert != suspicion:
		exposure = light
		mist_cover = in_mist
		suspicion = stepped_alert
		queue_redraw()


func set_location(value: String) -> void:
	if value == location:
		return
	location = value
	if not location.is_empty():
		show_notice(location, 3.6)


func set_aiming(value: bool) -> void:
	if aiming != value:
		aiming = value
		queue_redraw()


func show_notice(value: String, duration: float) -> void:
	notice = value
	notice_time = duration
	queue_redraw()


func set_layout(factor: float, show_preview: bool, map_bounds: Rect2) -> void:
	hud_scale = factor
	preview = show_preview
	minimap_bounds = map_bounds
	queue_redraw()


func _draw() -> void:
	if preview:
		_draw_chip("E  Browse market stall", 157.0, 1.0, true)
		return
	if blood > 0.0:
		draw_texture_rect(BLOOD_EDGE, Rect2(Vector2.ZERO, size), false, Color(1.0, .90, .85, blood * .80))
	if phase_seconds >= 0:
		_draw_phase()
	if score_opacity > 0.0:
		_draw_night_score()
	if wanted > 0:
		_draw_wanted()
	if not gun_status.is_empty():
		_draw_ammo()
	if exposure >= 0 or suspicion > 0.0:
		_draw_stealth_status()
	if aiming:
		var center := size * .5
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(center + direction * 4.0, center + direction * 8.0, MenuArt.INK, 3.0)
			draw_line(center + direction * 4.0, center + direction * 8.0, PAPER, 1.0)
	if not action.is_empty():
		_draw_chip(action, 157.0, 1.0, true, lock_progress)
	if notice_time > 0.0 and not notice.is_empty():
		var notice_bottom := 157.0 if action.is_empty() else 191.0
		_draw_chip(notice, notice_bottom, minf(notice_time * 2.0, 1.0), false)


func pursuit_bounds() -> Rect2:
	var score := scorebar_bounds()
	if wanted <= 0:
		return score
	var pursuit := _wanted_bounds(score)
	return score.merge(pursuit) if score.has_area() else pursuit


func _wanted_bounds(score: Rect2) -> Rect2:
	var factor := _score_scale()
	var width := maxf(1.0, minf(size.x - 32.0, 220.0 * factor))
	var phase_width := 165.0 * hud_scale
	var y := score.end.y + 6.0 if score.has_area() else (42.0 if (size.x - width) * .5 < phase_width else 14.0)
	return Rect2(Vector2(roundf((size.x - width) * .5), y), Vector2(width, 44.0 * factor))


func _draw_wanted() -> void:
	var factor := _score_scale()
	var panel := _wanted_bounds(scorebar_bounds())
	MenuArt.draw_plate(self, panel, .88)
	var label := "WANTED  %d/5  ·  HEALTH  %d/5" % [wanted, maxi(0, 5 - officer_hits)]
	draw_string(score_font, panel.position + Vector2(8, 17) * factor, label,
		HORIZONTAL_ALIGNMENT_CENTER, panel.size.x - 16.0 * factor, maxi(9, roundi(11.0 * factor)),
		MenuArt.STAMP_INK)
	var segment := (panel.size.x - 24.0 * factor) / 5.0
	for index in 5:
		var cell := Rect2(panel.position + Vector2(12.0 * factor + segment * index, 26.0 * factor),
			Vector2(maxf(1.0, segment - 4.0 * factor), 7.0 * factor))
		draw_rect(cell, MenuArt.WARNING if index < wanted else MenuArt.INK)


func _draw_ammo() -> void:
	var points := clampi(roundi(13.0 * hud_scale), 10, 20)
	var width := FONT.get_string_size(gun_status, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var panel := Rect2(Vector2(size.x - width - 42.0, size.y - 62.0 * hud_scale),
		Vector2(width + 24.0, 27.0 * hud_scale))
	MenuArt.draw_plate(self, panel)
	draw_string(FONT, panel.position + Vector2(12, 18.0 * hud_scale), gun_status,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, points, PAPER)


func _draw_night_score() -> void:
	var panel := scorebar_bounds()
	var factor := _score_scale()
	var opacity := score_opacity
	draw_texture_rect(MenuArt.STEEL, panel, false, Color(.92, .84, .78, opacity * .84))
	draw_rect(panel, Color(MenuArt.BRASS, opacity * .62), false)
	var margin := 12.0 * factor
	var left := panel.position.x + margin
	var right := panel.end.x - margin
	var baseline := panel.position.y + 20.0 * factor
	var captions := ["TONIGHT  %d KM" % night_haul, "BEST  %d KM" % best_haul]
	var points := roundi(13.0 * factor)
	var combined := score_font.get_string_size(captions[0], HORIZONTAL_ALIGNMENT_LEFT, -1, points).x \
		+ score_font.get_string_size(captions[1], HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	points = maxi(8, floori(float(points) * minf(1.0, (right - left - 8.0) / maxf(1.0, combined))))
	var best_width := score_font.get_string_size(captions[1], HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	draw_string(score_font, Vector2(left, baseline), captions[0], HORIZONTAL_ALIGNMENT_LEFT, -1, points,
		Color(MenuArt.STAMP_INK, opacity))
	draw_string(score_font, Vector2(right - best_width, baseline), captions[1], HORIZONTAL_ALIGNMENT_LEFT, -1, points,
		Color(MenuArt.ICE_BLUE, opacity))
	var meter := Rect2(Vector2(left, panel.position.y + 28.0 * factor),
		Vector2(maxf(1.0, right - left), roundf(10.0 * factor)))
	draw_rect(meter, Color(MenuArt.INK, opacity * .93))
	draw_rect(meter, Color(MenuArt.BRASS, opacity * .56), false)
	var target := last_haul if last_haul > 0 else best_haul
	var improving := best_haul > 0 and night_haul > best_haul
	var fill := meter.grow(-2.0)
	fill.size.x = floorf(fill.size.x * clampf(float(night_haul) / maxf(1.0, target), 0.0, 1.0)) if target > 0 else 0.0
	if fill.size.x > 0.0:
		var accent := MenuArt.STAMP_INK if improving else MenuArt.BRASS
		draw_rect(fill, Color(accent.darkened(.25), opacity * .77))
		draw_texture_rect(MenuArt.STEEL_FRAME, fill, false, Color(accent, opacity * .43))
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, 1.0)), Color(accent, opacity))
	var footer := "LAST NIGHT  %d KM" % last_haul
	if target == 0:
		footer = "MAKE IT TO DAWN TO SET A RECORD"
	elif improving:
		footer = "NEW BEST IF YOU MAKE IT TO DAWN"
	elif last_haul == 0:
		footer = "CHASING YOUR BEST NIGHT"
	var footer_size := maxi(9, roundi(10.0 * factor))
	draw_string(score_font, Vector2(left, panel.end.y - 10.0 * factor), footer,
		HORIZONTAL_ALIGNMENT_CENTER, maxf(1.0, right - left), footer_size, Color(MenuArt.PAPER, opacity * .9))


func _draw_phase() -> void:
	var clock := "%d:%02d" % [floori(phase_seconds / 60.0), phase_seconds % 60]
	var label := "%s  %s" % [phase, clock]
	var font_size := roundi(12.0 * hud_scale)
	var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var panel := Rect2(Vector2(15, 14), Vector2(width + 18.0 * hud_scale, 23.0 * hud_scale))
	MenuArt.draw_plate(self, panel)
	draw_string(FONT, panel.position + Vector2(9.0, FONT.get_ascent(font_size) / hud_scale + 5.0) * hud_scale,
		label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)


func _draw_stealth_status() -> void:
	var lit := exposure == 1
	var label := "Alert" if exposure < 0 else ("Lamplight" if lit else ("Mist cover" if mist_cover else "Shadow"))
	var tint := MenuArt.WARNING if suspicion >= .68 else (MenuArt.BRASS if lit else MenuArt.ICE_BLUE)
	var font_size := roundi(13.0 * hud_scale)
	var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var extra := 8.0 if suspicion > 0.0 else 0.0
	var panel := Rect2(Vector2(14, size.y - (70.0 + extra) * hud_scale),
		Vector2(maxf(width + 34.0 * hud_scale, 85.0 * hud_scale), (23.0 + extra) * hud_scale))
	MenuArt.draw_plate(self, panel)
	var marker := panel.position + Vector2(8, 8) * hud_scale
	draw_rect(Rect2(marker, Vector2(6, 6) * hud_scale), tint)
	draw_string(FONT, panel.position + Vector2(22, 15) * hud_scale, label,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, tint)
	if suspicion > 0.0:
		var bar := Rect2(panel.position + Vector2(8, 22) * hud_scale,
			Vector2(panel.size.x - 16.0 * hud_scale, 3.0 * hud_scale))
		draw_rect(bar, MenuArt.INK)
		bar.size.x *= suspicion
		draw_rect(bar, tint)


func _draw_chip(text: String, bottom: float, opacity: float, interaction: bool, progress := 0.0) -> void:
	var font_size := roundi((15.0 if interaction else 13.0) * hud_scale)
	var padding := 11.0 * hud_scale
	var margin := 12.0 * hud_scale
	var panel_y := size.y - bottom * hud_scale
	var vertical := FONT.get_height(font_size) + 13.0 * hud_scale
	var right := size.x - margin
	if not preview and panel_y < minimap_bounds.end.y and panel_y + vertical > minimap_bounds.position.y:
		right = minf(right, minimap_bounds.position.x - margin)
	var available := maxf(0.0, right - margin - padding * 2.0)
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	while width > available and font_size > 10:
		font_size -= 1
		width = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if width > available:
		var suffix_width := FONT.get_string_size("…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if available < suffix_width:
			return
		var shortened := text
		while width > available - suffix_width and not shortened.is_empty():
			shortened = shortened.left(-1)
			width = FONT.get_string_size(shortened, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		text = shortened.strip_edges() + "…"
		width = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var panel_width := width + padding * 2.0
	var panel_x := clampf((size.x - panel_width) * .5, margin, maxf(margin, right - panel_width))
	var panel := Rect2(Vector2(panel_x, panel_y), Vector2(panel_width, FONT.get_height(font_size) + 13.0 * hud_scale))
	MenuArt.draw_plate(self, panel, opacity, interaction)
	draw_string(FONT, panel.position + Vector2(padding, FONT.get_ascent(font_size) + 6.5 * hud_scale),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(PAPER, opacity))
	if progress > 0.0:
		var track := Rect2(Vector2(panel.position.x + 3.0, panel.end.y - 3.0), Vector2(panel.size.x - 6.0, 2.0))
		draw_rect(track, MenuArt.INK)
		track.size.x *= progress
		draw_rect(track, MenuArt.BRASS)
