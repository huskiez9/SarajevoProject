extends Button

signal item_dropped(item: String, from_slot: int, to_slot: int)

const Sprites := preload("res://city/ui/item_sprites.gd")
const FONT := preload("res://city/civic/street_font.tres")
const MenuArt := preload("res://city/ui/menu_art.gd")
const PAPER := MenuArt.PAPER

var cell_size := 46.0
var item := ""
var count := 0
var resale_value := 0
var quick_index := -1
var highlighted := false


func _ready() -> void:
	custom_minimum_size = Vector2.ONE * cell_size
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not item.is_empty() or quick_index >= 0 else Control.CURSOR_ARROW
	focus_mode = Control.FOCUS_ALL if not item.is_empty() or quick_index >= 0 else Control.FOCUS_NONE
	if not item.is_empty():
		tooltip_text = "%s ×%d" % [item, count]
		if resale_value > 0:
			tooltip_text += "  ·  %d KM resale" % resale_value
	elif quick_index >= 0:
		tooltip_text = "Quickbar slot %d" % (quick_index + 1)
	add_theme_stylebox_override("normal", _frame(MenuArt.PANEL, MenuArt.EDGE, 1))
	add_theme_stylebox_override("hover", _frame(MenuArt.PANEL.lightened(.12), MenuArt.ICE_BLUE, 1))
	add_theme_stylebox_override("pressed", _frame(MenuArt.PANEL.lightened(.22), MenuArt.PAPER, 1))
	var outline := _frame(Color.TRANSPARENT, PAPER, 2)
	outline.draw_center = false
	add_theme_stylebox_override("focus", outline)


func _draw() -> void:
	if highlighted:
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(MenuArt.ICE_BLUE, .19))
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), PAPER, false, 1.5)
	var texture := Sprites.texture_for(item)
	if texture != null:
		var side := minf(size.x, size.y) - 10.0
		draw_texture_rect(texture, Rect2((size - Vector2.ONE * side) * .5, Vector2.ONE * side), false)
	if quick_index >= 0:
		_number(str(quick_index + 1), Vector2(5, 14))
	if resale_value > 0 and quick_index < 0:
		_number("%d KM" % resale_value, Vector2(5, 14))
	if count > 1:
		var label := "99+" if count > 99 else str(count)
		var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		_number(label, Vector2(size.x - width - 4, size.y - 5))


func _number(label: String, at: Vector2) -> void:
	draw_string(FONT, at + Vector2.ONE, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#201817"))
	draw_string(FONT, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)


func _get_drag_data(_at: Vector2) -> Variant:
	if item.is_empty():
		return null
	var preview := TextureRect.new()
	preview.texture = Sprites.texture_for(item)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	preview.custom_minimum_size = Vector2(32, 32)
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	set_drag_preview(preview)
	return {"inventory_item": item, "from_slot": quick_index}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("inventory_item") and data.has("from_slot") 		and (quick_index >= 0 or data.from_slot >= 0)


func _drop_data(_at: Vector2, data: Variant) -> void:
	item_dropped.emit(data.inventory_item, data.from_slot, quick_index)


func _frame(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = fill
	frame.border_color = border
	frame.set_border_width_all(width)
	frame.set_corner_radius_all(3)
	return frame
