extends Control

const Art := preload("res://city/ui/menu_art.gd")

var title := ""
var elapsed := 0.0
var type := Art.display_font()


func _ready() -> void:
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
	draw_rect(Rect2(Vector2.ZERO,size),Art.INK)
	var t := smoothstep(0.0,1.0,elapsed)
	var at := Vector2(lerpf(w*.12,w*.87,t),lerpf(h*.71,h*.42,t))
	draw_set_transform(at,-.18,Vector2.ONE*unit)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-350,-18),Vector2(82,-18),Vector2(109,24),Vector2(-318,24)
	]),Art.ORANGE)
	draw_line(Vector2(-245,36),Vector2(52,36),Art.ICE_BLUE,5.0,true)
	_draw_runner(elapsed*TAU*3.6)
	draw_set_transform(Vector2.ZERO)
	var width := w*.84
	var points := maxi(12,roundi(39*unit))
	var text_width := type.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	if text_width > width:
		points = maxi(12,floori(points*width/text_width))
	draw_string(type,Vector2(w*.08,h*.19),title,HORIZONTAL_ALIGNMENT_LEFT,width,points,Art.PAPER)


func _draw_runner(phase: float) -> void:
	var hip := Vector2(0,2+sin(phase*2.0)*3.0)
	var shoulder := hip+Vector2(13,-32)
	for index in 2:
		var angle := phase+PI*index
		var knee := hip+Vector2(sin(angle)*26,23-6*cos(angle))
		var foot := knee+Vector2(sin(angle-.90)*21,18-8*sin(angle))
		var elbow := shoulder+Vector2(-sin(angle)*20-2,15)
		var hand := elbow+Vector2(13+7*cos(angle),-12)
		var ink := Art.PAPER if index==1 else Art.ICE_BLUE
		draw_polyline(PackedVector2Array([hip,knee,foot]),ink,7.0,true)
		draw_polyline(PackedVector2Array([shoulder,elbow,hand]),ink,5.5,true)
	draw_line(hip,shoulder,Art.PAPER,13.0,true)
	draw_circle(shoulder+Vector2(7,-14),9.1,Art.PAPER,true,-1.0,true)
