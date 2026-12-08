extends Control

const MenuArt := preload("res://city/ui/menu_art.gd")

var destination := ""
var station := ""
var elapsed := 0.0
var display_font := MenuArt.display_font()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func begin(landmark: String, stop: String) -> void:
	destination = landmark
	station = stop
	elapsed = 0.0
	modulate.a = 1.0
	show()


func _process(delta: float) -> void:
	if visible:
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var w := size.x
	var h := size.y
	var unit := minf(w / 840.0, h / 480.0)
	var left := w * .08
	var width := w - left * 2.0
	draw_rect(Rect2(Vector2.ZERO, size), MenuArt.INK)
	var progress := smoothstep(0.0, 1.35, elapsed)
	var origin := Vector2(lerpf(-w*.19,w*.72,progress), lerpf(h*.72,h*.49,progress))
	var car_width := minf(w*.61, 565.0*unit)
	var car_height := car_width * .24

	# The tram and the two cuts of color travel as a single composition.
	draw_set_transform(origin, -atan2(h*.23,w*.91))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-car_width*.69,-car_height*.29), Vector2(car_width*.59,-car_height*.29),
		Vector2(car_width*.49,car_height*.34), Vector2(-car_width*.78,car_height*.34)
	]), MenuArt.ORANGE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-car_width*.58,car_height*.38), Vector2(car_width*.22,car_height*.38),
		Vector2(car_width*.20,car_height*.43), Vector2(-car_width*.60,car_height*.43)
	]), MenuArt.ICE_BLUE)
	_draw_tram(car_width, car_height)
	draw_set_transform(Vector2.ZERO)
	_print_at("Line 3   /   5 KM", Vector2(left,h*.19), width, 19*unit, MenuArt.BRASS)
	_print_at(destination, Vector2(left,h*.265), width, 42*unit, MenuArt.PAPER)
	_print_at("Alight at " + station, Vector2(left,h*.84), width, 22*unit, MenuArt.PAPER)


func _draw_tram(width: float, height: float) -> void:
	var left := -width*.5
	var right := width*.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(left,-height*.36), Vector2(left+height*.19,-height*.5),
		Vector2(right-height*.25,-height*.5), Vector2(right,-height*.30),
		Vector2(right,height*.32), Vector2(left,height*.32)
	]), MenuArt.PAPER)
	draw_rect(Rect2(left+width*.07,-height*.34,width*.86,height*.29), MenuArt.INK)
	for x in [-width*.21,0.0,width*.21]:
		draw_rect(Rect2(x-height*.023,-height*.34,height*.046,height*.29), MenuArt.PAPER)
	for x in [-width*.28,width*.28]:
		draw_circle(Vector2(x,height*.31),height*.12,MenuArt.INK,true,-1.0,true)
	draw_line(Vector2(-height*.13,-height*.50),Vector2(height*.23,-height*.74),
		MenuArt.PAPER,maxf(2.0,height*.03),true)


func _print_at(value: String, at: Vector2, width: float, height: float, tint: Color) -> void:
	var font_size := maxi(10,floori(height))
	var measured := display_font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	if measured > width:
		font_size = maxi(10,floori(font_size * width / measured))
	draw_string(display_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, tint)
