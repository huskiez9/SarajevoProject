extends Control

signal slot_changed(item: String)

const Tools := preload("res://city/ui/tool_sprites.gd")
const Stock := preload("res://city/civic/black_market_stock.gd")
const ItemSprites := preload("res://city/ui/item_sprites.gd")

const MenuArt := preload("res://city/ui/menu_art.gd")
const FONT := preload("res://city/civic/street_font.tres")
const FRAME := MenuArt.GLASS
const PAPER := MenuArt.PAPER
const DRAG_STEP := 28.0
const Inventory := preload("res://city/ui/inventory.gd")

var inventory: Inventory
var gear: Node
var show_held := false

var selected := -1
var selected_tool := 0
var inspected_tool := -1
var inspection_time := 0.0
const TOOL_TINT := Color("#a9a9aa")
var dragging := false
var drag_distance := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -74
	offset_right = 74
	offset_top = -97
	offset_bottom = -21

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if inspection_time > 0.0:
			inspection_time = maxf(0.0, inspection_time - delta)
			if inspection_time == 0.0:
				inspected_tool = -1
				queue_redraw()
	else:
		var hovered := -1
		for index in Tools.START_TOOLS.size():
			if _tool_rect(index).has_point(get_local_mouse_position()):
				hovered = index
				break
		if hovered != inspected_tool:
			inspected_tool = hovered
			queue_redraw()


func _input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		dragging = false
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = event.pressed
			drag_distance = 0.0
			get_viewport().set_input_as_handled()
		elif dragging and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_select(posmod(maxi(0, selected) + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 3))
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			inspected_tool = posmod((selected_tool if inspected_tool < 0 else inspected_tool) + step, Tools.START_TOOLS.size())
			inspection_time = 1.65
			queue_redraw()
			get_viewport().set_input_as_handled()
	elif dragging and event is InputEventMouseMotion:
		drag_distance += event.screen_relative.x
		var steps := int(drag_distance / DRAG_STEP)
		if steps:
			_select(posmod(maxi(0, selected) + steps, 3))
			drag_distance -= steps * DRAG_STEP
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not event is InputEventKey or not event.pressed or event.echo:
		return
	var slot: int = [KEY_1, KEY_2, KEY_3].find(event.physical_keycode)
	if slot >= 0:
		_select(slot)
		get_viewport().set_input_as_handled()
		return
	var tool := Tools.TOOL_KEYS.find(event.physical_keycode)
	if tool >= 0:
		selected_tool = tool
		selected = -1
		sync_equipment()
		get_viewport().set_input_as_handled()

func _select(slot: int) -> void:
	selected = slot
	sync_equipment()


func sync_equipment() -> void:
	slot_changed.emit(_equipped_item())
	queue_redraw()

func _equipped_item() -> String:
	return Tools.START_TOOLS[selected_tool] if selected < 0 else inventory.slots[selected]


func _tool_rect(index: int) -> Rect2:
	return Rect2(23 + index * 35, 49, 32, 23)


func _draw_tools() -> void:
	for index in Tools.START_TOOLS.size():
		var area := _tool_rect(index)
		draw_rect(area, Color("#272728c7"))
		var active := selected < 0 and selected_tool == index
		draw_rect(area, Color("#aeacaa") if active else Color("#666568"), false)
		draw_texture_rect(Tools.texture_for(Tools.START_TOOLS[index]),
			Rect2(area.position + Vector2(10, 2), Vector2(19, 19)), false, TOOL_TINT)
		draw_string(FONT, area.position + Vector2(3, 10), str(index + 4), HORIZONTAL_ALIGNMENT_LEFT,
			-1.0, 9, Color("#c2c0be"))
	if inspected_tool >= 0:
		var hint: String = Tools.TOOL_HINTS[inspected_tool]
		var width := FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var x := (size.x - width) * .5
		draw_rect(Rect2(x - 5, 76, width + 10, 14), Color("#262627b0"))
		draw_string(FONT, Vector2(x, 86), hint, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, Color("#c3c1bfd1"))


func _draw() -> void:
	MenuArt.draw_plate(self, Rect2(4, 0, 140, 45))
	for i in 3:
		var slot := Rect2(9 + i * 45, 5, 40, 35)
		MenuArt.draw_plate(self, slot, 1.0, i == selected)
		draw_string(FONT,slot.position + Vector2(4,12),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,11,PAPER)
		if inventory != null and not inventory.slots[i].is_empty():
			var item := inventory.slots[i]
			if Stock.is_hook(item) and gear.is_deployed():
				continue
			var texture := ItemSprites.texture_for(item)
			draw_texture_rect(texture, Rect2(slot.position + Vector2(10, 5), Vector2(28, 28)), false)
			var count: int = inventory.items.get(item, 0)
			if count > 1:
				var label := "99+" if count > 99 else str(count)
				var width := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				var corner := slot.end - Vector2(width + 3.0, 3.0)
				draw_string(FONT, corner + Vector2.ONE, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, FRAME)
				draw_string(FONT, corner, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)
	_draw_tools()
	if show_held and inventory != null:
		var item := _equipped_item()
		if Stock.is_hook(item) and gear.is_deployed():
			return
		var held := ItemSprites.texture_for(item) if Stock.weapon_kind(item).is_empty() else null
		if held != null:
			var x := minf(205.0, get_viewport_rect().size.x * .21)
			if Stock.is_lamp(item):
				draw_set_transform(Vector2(74.0 + x + 48.0, -3.0), .36)
				var tint := Color.WHITE if gear.lamp_on else MenuArt.ICE_BLUE
				draw_texture_rect(held, Rect2(-Vector2(62, 62), Vector2(124, 124)), false, tint)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture_rect(held, Rect2(Vector2(74.0 + x, -56.0), Vector2(112, 112)), false)
