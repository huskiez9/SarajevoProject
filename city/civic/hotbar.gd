extends Control

const FONT := preload("res://city/civic/street_font.tres")
const FRAME := Color("#332923")
const GOLD := Color("#ae8f58")
const PAPER := Color("#e3cea3")
const DRAG_STEP := 28.0

var selected := 0
var dragging := false
var drag_distance := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(4,0,140,45), FRAME)
	draw_rect(Rect2(5,1,138,43), GOLD, false)
	for i in 3:
		var slot := Rect2(9 + i * 45, 5, 40, 35)
		draw_rect(slot, Color("#735c42") if i == selected else Color("#463930"))
		draw_rect(slot, PAPER if i == selected else GOLD.darkened(.35), false)
		draw_string(FONT,slot.position + Vector2(4,12),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,11,PAPER)
