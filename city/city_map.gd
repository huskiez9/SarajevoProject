@tool
extends Node3D

const SURFACE_SHADER = preload("res://city/surfaces.gdshader")
const PALETTE = {
	"Ground": Color("#64634d"),
	"Park": Color("#556640"),
	"Water": Color("#425e60"),
	"Road": Color("#5e5954"),
	"Paving": Color("#b1a087"),
	"Roof": Color("#8a5e53"),
	"Facade": Color("#aa9981"),
}

func _ready() -> void:
	var mesh_instance := $Geometry/SarajevoGeometry as MeshInstance3D
	assert(mesh_instance.mesh.get_surface_count() == PALETTE.size())
	for index in mesh_instance.mesh.get_surface_count():
		var label := mesh_instance.mesh.surface_get_material(index).resource_name
		assert(PALETTE.has(label), "Unknown imported city surface: " + label)
		var material := ShaderMaterial.new()
		material.shader = SURFACE_SHADER
		material.set_shader_parameter("surface_type", PALETTE.keys().find(label))
		material.set_shader_parameter("color", PALETTE[label])
		mesh_instance.set_surface_override_material(index, material)

	if not Engine.is_editor_hint():
		mesh_instance.create_trimesh_collision()
