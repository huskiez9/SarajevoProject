extends Control

const Art := preload("res://city/ui/menu_art.gd")

var title := ""
var elapsed := 0.0
var type := Art.display_font()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func begin(location: String) -> void:
	title = location
	elapsed = 0.0
	modulate.a = 1.0
	show()


func _process(delta: float) -> void:
	if visible:
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 2.0 or h < 2.0:
		return
	var unit := minf(w/850.0,h/500.0)
	Art.draw_dark_panel(self, size)
	var t := smoothstep(0.0,1.0,elapsed)
	var at := Vector2(lerpf(w*.12,w*.87,t),lerpf(h*.71,h*.42,t))
	draw_set_transform(at,-atan2(h*.29,w*.75),Vector2.ONE*unit)
	Art.draw_travel_strip(self, PackedVector2Array([
		Vector2(-350,-18),Vector2(82,-18),Vector2(109,24),Vector2(-318,24)
	]))
	draw_line(Vector2(-245,36),Vector2(52,36),Art.BRASS,2.0,true)
	_draw_runner()
	draw_set_transform(Vector2.ZERO)
	var width := w*.84
	var points := maxi(12,roundi(39*unit))
	var label := title.to_upper()
	var text_width := type.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	if text_width > width:
		points = maxi(12,floori(points*width/text_width))
	draw_string(type,Vector2(w*.08,h*.19),label,HORIZONTAL_ALIGNMENT_LEFT,width,points,Art.STAMP_INK)


func _draw_runner() -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(-7,-3), Vector2(6,0), Vector2(-18,26),
		Vector2(-46,35), Vector2(-48,28), Vector2(-25,18)
	]),Art.ICE_BLUE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(7,-32), Vector2(16,-29), Vector2(0,-11),
		Vector2(-24,-18), Vector2(-22,-24), Vector2(-4,-20)
	]),Art.ICE_BLUE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(12,-38), Vector2(24,-33), Vector2(15,-12),
		Vector2(3,1), Vector2(-11,-2), Vector2(-3,-22)
	]),Art.PAPER)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8,-6), Vector2(7,-8), Vector2(33,6), Vector2(31,15),
		Vector2(14,38), Vector2(5,36), Vector2(22,12), Vector2(-6,6)
	]),Art.PAPER)
	draw_colored_polygon(PackedVector2Array([
		Vector2(17,-34), Vector2(25,-34), Vector2(29,-20),
		Vector2(46,-26), Vector2(49,-18), Vector2(23,-10)
	]),Art.PAPER)
	draw_circle(Vector2(24,-46),9.5,Art.PAPER,true,-1.0,true)
