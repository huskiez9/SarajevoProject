extends MeshInstance3D

var cloth := ImmediateMesh.new()
var finish := StandardMaterial3D.new()
var spread := 0.0
var turn := 0.0
var clock := 0.0


func _ready() -> void:
	mesh = cloth
	finish.albedo_color = Color("#625951")
	finish.albedo_texture = preload("res://city/civic/backpack_canvas.png")
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	finish.roughness = 1.0
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


func pose(delta: float, gliding: bool, yaw_impulse: float) -> void:
	clock += delta
	spread = move_toward(spread, float(gliding), delta * 3.9)
	turn = clampf(turn + yaw_impulse * 2.4, -1.0, 1.0)
	turn = move_toward(turn, 0.0, delta * 2.2)
	visible = spread > .02 or absf(turn) > .12
	if not visible:
		return
	cloth.clear_surfaces()
	cloth.surface_begin(Mesh.PRIMITIVE_TRIANGLES, finish)
	for side: float in [-1.0, 1.0]:
		for strip in 7:
			var a := float(strip) / 7.0
			var b := float(strip + 1) / 7.0
			_edge(side, a, 0.0)
			_edge(side, b, 0.0)
			_edge(side, b, 1.0)
			_edge(side, a, 0.0)
			_edge(side, b, 1.0)
			_edge(side, a, 1.0)
	cloth.surface_end()


func _edge(side: float, along: float, inner: float) -> void:
	var wake := maxf(0.0, turn * side)
	var fold := sin(clock * (6.0 + spread * 5.0) - along * 9.0 + side) * (.009 + spread * .018)
	var x := .67 - spread * along * .30 - wake * along * .18 + inner * .22
	var y := -.40 + spread * along * .24 + fold - inner * .12
	cloth.surface_set_uv(Vector2(along, inner))
	cloth.surface_add_vertex(Vector3(side * x, y, -.60 - along * .08))
