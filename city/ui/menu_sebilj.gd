extends SubViewportContainer

const Sebilj := preload("res://city/sebilj.gd")
const MenuArt := preload("res://city/ui/menu_art.gd")
const TURN_SPEED := TAU / 24.0

var studio: SubViewport
var model: Node3D


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_shrink = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	studio = SubViewport.new()
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.gui_disable_input = true
	add_child(studio)

	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a29b92")
	environment.ambient_light_energy = .65
	var world := WorldEnvironment.new()
	world.environment = environment
	studio.add_child(world)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.40
	key.light_color = Color("#f9d4ad")
	key.rotation_degrees = Vector3(-44,-30,0)
	studio.add_child(key)

	var fountain := Sebilj.new()
	fountain.display_materials = {
		"Trim": _weathered(Color("#a29986"), .10),
		"DarkWood": _weathered(Color("#523a30"), .05),
		"Copper": _weathered(Color("#9b6750"), .22),
		"Metal": _weathered(Color("#a28465"), .32),
		"Water": _weathered(Color("#525652"), .26),
	}
	model = fountain
	model.rotation.y = .25
	studio.add_child(model)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(9.0,7.5,13.0)
	studio.add_child(camera)
	camera.look_at(Vector3(0,2.75,0))
	camera.make_current()
	resized.connect(_frame_camera.bind(camera))
	_frame_camera(camera)
	visibility_changed.connect(_update_visibility)
	_update_visibility()


func _process(delta: float) -> void:
	model.rotate_y(delta * TURN_SPEED)


func _frame_camera(camera: Camera3D) -> void:
	var aspect := size.x / maxf(1.0, size.y)
	camera.size = maxf(8.0, 7.5 / maxf(.1, aspect))


func _update_visibility() -> void:
	var active := is_visible_in_tree()
	studio.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	set_process(active)


func _weathered(tint: Color, metallic: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://city/ui/sebilj_weathered.gdshader")
	material.set_shader_parameter("steel", MenuArt.STEEL)
	material.set_shader_parameter("finish", tint)
	material.set_shader_parameter("metallic", metallic)
	return material
