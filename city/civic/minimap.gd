extends Control

const CLUBS := preload("res://city/civic/clubs.gd")
const MAP := preload("res://city/minimap.png")
const FONT := preload("res://city/civic/street_font.tres")
const WORLD_ORIGIN := Vector2(15360, 9216)
const RADIUS_METERS := 245.0
const MAP_SIZE := 174.0

var player: Node3D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -MAP_SIZE - 26
	offset_right = -16
	offset_top = 14
	offset_bottom = MAP_SIZE + 46
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(player):
		return
	var center := Vector2(player.global_position.x, player.global_position.z)
	var box := Rect2(Vector2(5,5), Vector2(MAP_SIZE, MAP_SIZE))
	var half_world := Vector2.ONE * RADIUS_METERS
	var source := Rect2((center + WORLD_ORIGIN - half_world) / 6.0, half_world / 3.0)
	draw_rect(Rect2(Vector2.ZERO, Vector2(MAP_SIZE+10, MAP_SIZE+30)), Color("#332923"))
	draw_rect(Rect2(1,1,MAP_SIZE+8,MAP_SIZE+28), Color("#ae8f58"), false)
	draw_rect(box, Color("#e0cfa7"))
	draw_texture_rect_region(MAP, box, source)
	var clip := PackedVector2Array([box.position, Vector2(box.end.x,box.position.y),
		box.end, Vector2(box.position.x,box.end.y)])
	for club in CLUBS.AREAS.size():
		var tint: Color = CLUBS.COLORS[club]
		for area: Array in CLUBS.AREAS[club]:
			var poly := PackedVector2Array()
			for point: Vector2 in area:
				poly.append(box.get_center() + (point - center) * (MAP_SIZE / (2.0 * RADIUS_METERS)))
			for cropped: PackedVector2Array in Geometry2D.intersect_polygons(poly, clip):
				draw_colored_polygon(cropped, Color(tint, .40))
				cropped.append(cropped[0])
				draw_polyline(cropped, tint, 1.15)
	var heading := -player.global_basis.z
	var forward := Vector2(heading.x, heading.z).normalized()
	var side := forward.orthogonal()
	var pin := box.get_center()
	var arrow := PackedVector2Array([pin + forward*8, pin-forward*4+side*4,
		pin-forward*1.5, pin-forward*4-side*4])
	draw_colored_polygon(arrow, Color("#fff0cd"))
	arrow.append(arrow[0])
	draw_polyline(arrow,Color("#202728"),1.0)
	draw_rect(box, Color("#ae8f58"),false,1)
	draw_circle(Vector2(box.end.x-10,box.position.y+10),8,Color("#e0cfa7"))
	draw_string(FONT,Vector2(box.end.x-13,box.position.y+12),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#332923"))
	for i in CLUBS.NAMES.size():
		var x := 8.0 + i*76.0
		draw_rect(Rect2(x,MAP_SIZE+14,7,7),CLUBS.COLORS[i])
		draw_string(FONT,Vector2(x+11,MAP_SIZE+22),CLUBS.MAP_LABELS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#eae1c9"))
