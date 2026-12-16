extends Node3D

const SHOT_FLASH_TIME := 0.065
const CARRY_HEIGHT := 1.15
const SHOULDER_OFFSET := 0.25

var muzzle_flash: Node3D
var flash_remaining := 0.0


func _ready() -> void:
	var steel := _finish(Color("#494845"))
	var edge := _finish(Color("#756d5e"))
	var body := _finish(Color("#322e2b"))
	_box(self, Vector3(0.09, 0.10, 0.27), Vector3(0.0, 0.0, -0.04), steel)
	_box(self, Vector3(0.055, 0.048, 0.22), Vector3(0.0, 0.0, 0.18), body)
	_box(self, Vector3(0.048, 0.10, 0.054), Vector3(0.0, -0.07, -0.09), body)
	_box(self, Vector3(0.043, 0.040, 0.22), Vector3(0.0, 0.017, -0.27), edge)
	_box(self, Vector3(0.033, 0.029, 0.041), Vector3(0.0, 0.017, -0.386), steel)
	muzzle_flash = Node3D.new()
	muzzle_flash.position = Vector3(0.0, 0.017, -0.447)
	add_child(muzzle_flash)
	var amber := _finish(Color("#ffba5e"))
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var flash_mesh := _box(muzzle_flash, Vector3(0.062, 0.062, 0.062), Vector3.ZERO, amber)
	flash_mesh.rotation = Vector3(0.78, 0.35, 0.78)
	_box(muzzle_flash, Vector3(0.025, 0.025, 0.125), Vector3(0.0, 0.0, -0.027), amber)
	muzzle_flash.hide()
	set_process(false)


func aim(direction: Vector3) -> void:
	var heading := Vector3(direction.x, 0.0, direction.z).normalized()
	if heading.is_zero_approx():
		return
	var lateral := heading.cross(Vector3.UP)
	var elevation := clampf(direction.normalized().y, -0.27, 0.27)
	global_basis = Basis.looking_at(heading + Vector3.UP * elevation)
	position = Vector3.UP * CARRY_HEIGHT + get_parent_node_3d().global_basis.inverse() * lateral * SHOULDER_OFFSET


func flash() -> void:
	flash_remaining = SHOT_FLASH_TIME
	muzzle_flash.show()
	set_process(true)


func _process(delta: float) -> void:
	flash_remaining -= delta
	if flash_remaining <= 0.0:
		muzzle_flash.hide()
		set_process(false)


func _finish(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	return material


func _box(parent: Node3D, dimensions: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	box.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.position = at
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh
