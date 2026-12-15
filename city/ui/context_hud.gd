extends Control

const FONT := preload("res://city/civic/street_font.tres")
const MenuArt := preload("res://city/ui/menu_art.gd")
const PAPER := MenuArt.PAPER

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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if notice_time > 0.0:
		notice_time = maxf(notice_time - delta, 0.0)
		queue_redraw()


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
		_draw_chip("E  Browse market stall", 116.0, 1.0, true)
		return
	if phase_seconds >= 0:
		_draw_phase()
	if exposure >= 0 or suspicion > 0.0:
		_draw_stealth_status()
	if aiming:
		var center := size * .5
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(center + direction * 4.0, center + direction * 8.0, MenuArt.INK, 3.0)
			draw_line(center + direction * 4.0, center + direction * 8.0, PAPER, 1.0)
	if not action.is_empty():
		_draw_chip(action, 116.0, 1.0, true, lock_progress)
	if notice_time > 0.0 and not notice.is_empty():
		var notice_bottom := 116.0 if action.is_empty() else 150.0
		_draw_chip(notice, notice_bottom, minf(notice_time * 2.0, 1.0), false)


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
