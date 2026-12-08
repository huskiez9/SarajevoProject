extends Control

signal slot_changed(item: String)

const Sprites := preload("res://city/ui/tool_sprites.gd")
const ItemSprites := preload("res://city/ui/item_sprites.gd")

const FONT := preload("res://city/civic/street_font.tres")
const FRAME := Color("#172024ed")
const GOLD := Color("#90866b")
const PAPER := Color("#ede4cb")
const DRAG_STEP := 28.0
const Inventory := preload("res://city/ui/inventory.gd")

var inventory: Inventory
var gear: Node
var show_held := false

var selected := 0
var dragging := false
var drag_distance := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -74
	offset_right = 74
	offset_top = -66
	offset_bottom = -21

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
			_select(posmod(selected + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 3))
			get_viewport().set_input_as_handled()
	elif dragging and event is InputEventMouseMotion:
		drag_distance += event.screen_relative.x
		var steps := int(drag_distance / DRAG_STEP)
		if steps:
			_select(posmod(selected + steps, 3))
			drag_distance -= steps * DRAG_STEP
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not event is InputEventKey or not event.pressed or event.echo:
		return
	var slot: int = [KEY_1, KEY_2, KEY_3].find(event.physical_keycode)
	if slot >= 0:
		_select(slot)
		get_viewport().set_input_as_handled()

func _select(slot: int) -> void:
	selected = slot
	sync_equipment()


func sync_equipment() -> void:
	slot_changed.emit(inventory.slots[selected])
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(4,0,140,45), FRAME)
	draw_rect(Rect2(5,1,138,43), GOLD, false)
	for i in 3:
		var slot := Rect2(9 + i * 45, 5, 40, 35)
		draw_rect(slot, Color("#464d48") if i == selected else Color("#283033"))
		draw_rect(slot, PAPER if i == selected else GOLD.darkened(.35), false)
		draw_string(FONT,slot.position + Vector2(4,12),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,11,PAPER)
		if inventory != null and not inventory.slots[i].is_empty():
			var item := inventory.slots[i]
			if item == Sprites.GRAPPLE and gear.is_deployed():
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
	if show_held and inventory != null:
		var item := inventory.slots[selected]
		if item == Sprites.GRAPPLE and gear.is_deployed():
			return
		var held := ItemSprites.texture_for(item)
		if held != null:
			var x := minf(205.0, get_viewport_rect().size.x * .21)
			if item == Sprites.FLASHLIGHT:
				draw_set_transform(Vector2(74.0 + x + 48.0, -3.0), .36)
				var tint := Color.WHITE if gear.lamp_on else Color("#b5a99a")
				draw_texture_rect(held, Rect2(-Vector2(62, 62), Vector2(124, 124)), false, tint)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture_rect(held, Rect2(Vector2(74.0 + x, -56.0), Vector2(112, 112)), false)
