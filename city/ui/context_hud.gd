extends Control

const FONT := preload("res://city/civic/street_font.tres")
const PAPER := Color("#ece5d2")
const BACKGROUND := Color("#172024dd")
const EDGE := Color("#9f9479")

var hud_scale := 1.0
var preview := false
var action := ""
var market_offer := ""
var notice := ""
var notice_time := 0.0
var location := ""
var aiming := false
var exposure := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if notice_time > 0.0:
		notice_time = maxf(notice_time - delta, 0.0)
		queue_redraw()


func set_action(value: String) -> void:
	if value != action:
		action = value
		queue_redraw()


func set_market_offer(value: String) -> void:
	if value != market_offer:
		market_offer = value
		queue_redraw()


func set_exposure(value: int) -> void:
	if value != exposure:
		exposure = value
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


func set_layout(factor: float, show_preview: bool) -> void:
	hud_scale = factor
	preview = show_preview
	queue_redraw()


func _draw() -> void:
	if preview:
		_draw_chip("E  Browse market stall", 116.0, 1.0, true)
		return
	if exposure >= 0:
		var tint := Color("#edbb7d") if exposure == 1 else Color("#a9c2bc")
		var position := Vector2(25.0, size.y - 60.0 * hud_scale)
		var radius := 4.0 * hud_scale
		var font_size := roundi(13.0 * hud_scale)
		var label := "Lamplight" if exposure == 1 else "Shadow"
		var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_rect(Rect2(position - Vector2(10, 11) * hud_scale, Vector2(width + 34.0 * hud_scale, 23.0 * hud_scale)), BACKGROUND)
		draw_circle(position, radius, tint)
		draw_string(FONT, position + Vector2(13.0 * hud_scale, 4.0 * hud_scale), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
	if aiming:
		var center := size * .5
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(center + direction * 4.0, center + direction * 8.0, Color("#211b17"), 3.0)
			draw_line(center + direction * 4.0, center + direction * 8.0, PAPER, 1.0)
	if not action.is_empty():
		_draw_chip(action, 116.0, 1.0, true)
	if not market_offer.is_empty():
		_draw_chip(market_offer, 150.0, 1.0, true)
	if notice_time > 0.0 and not notice.is_empty():
		var notice_bottom := 184.0 if not market_offer.is_empty() else (116.0 if action.is_empty() else 150.0)
		_draw_chip(notice, notice_bottom, minf(notice_time * 2.0, 1.0), false)


func _draw_chip(text: String, bottom: float, opacity: float, interaction: bool) -> void:
	var font_size := roundi((15.0 if interaction else 13.0) * hud_scale)
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	while width > size.x - 52.0 and font_size > 9:
		font_size -= 1
		width = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var vertical := FONT.get_height(font_size) + 13.0 * hud_scale
	var panel := Rect2(Vector2((size.x - width) * .5 - 11.0 * hud_scale, size.y - bottom * hud_scale),
		Vector2(width + 22.0 * hud_scale, vertical))
	draw_rect(panel, Color(BACKGROUND, BACKGROUND.a * opacity))
	if interaction:
		draw_rect(panel, Color(EDGE, .85 * opacity), false)
	draw_string(FONT, panel.position + Vector2(11.0 * hud_scale, FONT.get_ascent(font_size) + 6.5 * hud_scale),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(PAPER, opacity))
