extends Node3D

## Camera-local presentation for the three fictional black-market weapons.

const STEEL_TEXTURE := preload("res://city/ui/menu_steel_frame.png")
const WOOD_TEXTURE := preload("res://city/materials/oak.png")
const HOLD := Vector3(.29, -.225, -.58)
const REST_ROTATION := Vector3(-.06, -.09, -.035)
const RECOIL := {"pistol": Vector2(.16, .062), "shotgun": Vector2(.22, .112), "rifle": Vector2(.11, .041)}

var kind := ""
var _weapon: Node3D
var _mechanism: Node3D
var _flash: Node3D
var _pistol_feed: MeshInstance3D
var _steel: StandardMaterial3D
var _edge: StandardMaterial3D
var _black: StandardMaterial3D
var _wood: StandardMaterial3D
var _mark: StandardMaterial3D
var _bloom: StandardMaterial3D
var _clock := 0.0
var _kick := 0.0
var _flash_left := 0.0
var _reload_left := 0.0
var _reload_length := 0.0
var _raise := 0.0


func _ready() -> void:
	_steel = _finish(Color("#6c6761"), STEEL_TEXTURE)
	_edge = _finish(Color("#a49788"), STEEL_TEXTURE)
	_black = _finish(Color("#252321"))
	_wood = _finish(Color("#8f6146"), WOOD_TEXTURE)
	_mark = _finish(Color("#b89a70"))
	_bloom = _finish(Color("#ffd49a"))
	_bloom.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	set_process(false)


func equip(next_kind: String) -> void:
	if next_kind == kind:
		return
	kind = next_kind
	if is_instance_valid(_weapon):
		_weapon.hide()
		_weapon.queue_free()
		_weapon = null
	_kick = 0.0
	_flash_left = 0.0
	_reload_left = 0.0
	_raise = 1.0
	set_process(RECOIL.has(kind))
	if not RECOIL.has(kind):
		return
	_weapon = Node3D.new()
	add_child(_weapon)
	_mechanism = Node3D.new()
	_weapon.add_child(_mechanism)
	var muzzle: Vector3
	match kind:
		"pistol":
			muzzle = _pistol()
		"shotgun":
			muzzle = _shotgun()
		_:
			muzzle = _rifle()
	_flash = Node3D.new()
	_flash.position = muzzle
	_weapon.add_child(_flash)
	_tube(_flash, Vector3.ZERO, .007, .047, _bloom, 5).rotation.z = PI * .25
	_tube(_flash, Vector3.ZERO, .009, .091, _bloom, 5)
	_flash.hide()
	_pose(0.0)


func fire() -> void:
	if not is_instance_valid(_weapon):
		return
	_reload_left = 0.0
	_kick = 1.0
	_flash_left = .044
	_flash.rotate_z(1.7)
	_flash.show()


func reload(duration: float) -> void:
	if not is_instance_valid(_weapon):
		return
	_reload_length = maxf(.1, duration)
	_reload_left = _reload_length
	_kick = 0.0


func _process(delta: float) -> void:
	_pose(delta)


func _pose(delta: float) -> void:
	_clock += delta
	_raise = move_toward(_raise, 0.0, delta * 3.7)
	_kick = move_toward(_kick, 0.0, delta * 7.0)
	_flash_left = move_toward(_flash_left, 0.0, delta)
	_flash.visible = _flash_left > 0.0
	var recoil: Vector2 = RECOIL[kind]
	var impulse := _kick * _kick
	var reload_phase := 0.0
	var tilt := 0.0
	var pose := Vector3(.023, -.032, 0.0)
	var reload_rotation := Vector3(-.21, -.14, .43)
	if _reload_left > 0.0:
		_reload_left = move_toward(_reload_left, 0.0, delta)
		reload_phase = 1.0 - _reload_left / _reload_length
		tilt = smoothstep(0.0, .25, reload_phase) * (1.0 - smoothstep(.66, 1.0, reload_phase))
	var idle := Vector3(sin(_clock * 1.02) * .0016, sin(_clock * 1.63) * .0022, 0)
	if kind == "shotgun":
		pose.y = -.068
		reload_rotation = Vector3(-.26, -.06, .18)
	elif kind == "rifle":
		pose.x = .047
		reload_rotation = Vector3(-.14, -.26, .52)
	_weapon.position = HOLD + idle + pose * tilt + Vector3(0, -.13 * _raise, recoil.y * impulse)
	_weapon.rotation = REST_ROTATION + reload_rotation * tilt + Vector3(recoil.x * impulse - _raise * .20, 0, 0)
	var action := smoothstep(.23, .43, reload_phase) * (1.0 - smoothstep(.55, .79, reload_phase))
	_mechanism.position = Vector3.ZERO
	_mechanism.rotation = Vector3.ZERO
	match kind:
		"pistol":
			var settle := smoothstep(.70, .79, reload_phase) * (1.0 - smoothstep(.81, .92, reload_phase))
			_pistol_feed.position.y = -.149 - .068 * action
			_mechanism.position.z = .047 * maxf(settle, impulse)
		"shotgun":
			_mechanism.rotation.x = -.36 * action
		"rifle":
			_mechanism.position.y = -.068 * action
			_mechanism.rotation.z = -.22 * action


func _pistol() -> Vector3:
	_block(_weapon, Vector3(0, -.032, -.044), Vector3(.070, .046, .220), _edge)
	_block(_mechanism, Vector3(0, .005, -.056), Vector3(.068, .047, .239), _steel)
	_block(_mechanism, Vector3(0, .032, -.152), Vector3(.022, .012, .021), _black)
	_block(_mechanism, Vector3(0, .032, .043), Vector3(.050, .013, .022), _black)
	var grip := _block(_weapon, Vector3(0, -.092, .034), Vector3(.059, .129, .081), _black)
	grip.rotation.x = -.23
	_pistol_feed = _block(_weapon, Vector3(0, -.149, .047), Vector3(.061, .015, .085), _edge)
	for index in range(3):
		_block(_mechanism, Vector3(0, .029, .036 - index * .014), Vector3(.060, .003, .006), _edge)
	_tube(_mechanism, Vector3(0, .005, -.176), .028, .012, _edge)
	_tube(_mechanism, Vector3(0, .005, -.184), .015, .005, _black)
	return Vector3(0, .005, -.218)


func _shotgun() -> Vector3:
	_block(_weapon, Vector3(0, -.016, .022), Vector3(.109, .079, .193), _steel)
	_block(_weapon, Vector3(0, -.050, .160), Vector3(.083, .089, .141), _wood)
	_block(_weapon, Vector3(0, -.088, .097), Vector3(.070, .060, .086), _wood)
	_block(_weapon, Vector3(0, .034, .020), Vector3(.081, .013, .153), _edge)
	for side in [-1.0, 1.0]:
		_tube(_mechanism, Vector3(side * .027, .008, -.182), .025, .366, _steel)
		_tube(_mechanism, Vector3(side * .027, .008, -.369), .027, .014, _edge)
		_tube(_mechanism, Vector3(side * .027, .008, -.377), .017, .004, _black)
	_block(_mechanism, Vector3(0, -.044, -.188), Vector3(.098, .052, .147), _wood)
	_block(_mechanism, Vector3(0, .039, -.312), Vector3(.014, .014, .023), _mark)
	return Vector3(0, .008, -.413)


func _rifle() -> Vector3:
	_block(_weapon, Vector3(0, 0, -.022), Vector3(.087, .085, .249), _steel)
	_block(_weapon, Vector3(0, .048, -.031), Vector3(.062, .016, .208), _edge)
	_block(_weapon, Vector3(0, -.010, -.227), Vector3(.069, .069, .183), _wood)
	_block(_weapon, Vector3(0, -.042, .142), Vector3(.071, .080, .151), _black)
	_block(_weapon, Vector3(0, -.077, .065), Vector3(.063, .077, .067), _black)
	_block(_mechanism, Vector3(0, -.080, -.049), Vector3(.060, .092, .067), _steel).rotation.x = .10
	_block(_mechanism, Vector3(0, -.123, -.045), Vector3(.064, .015, .075), _edge)
	_tube(_weapon, Vector3(0, .010, -.299), .018, .178, _steel)
	_tube(_weapon, Vector3(0, .010, -.396), .022, .023, _edge)
	_tube(_weapon, Vector3(0, .010, -.409), .011, .005, _black)
	for index in range(4):
		_block(_weapon, Vector3(0, .051, -.130 + index * .029), Vector3(.055, .008, .007), _black)
	_block(_weapon, Vector3(0, .049, -.310), Vector3(.023, .030, .024), _black)
	_block(_weapon, Vector3(0, .066, -.310), Vector3(.009, .007, .009), _mark)
	return Vector3(0, .010, -.446)


func _block(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dimensions
	return _part(parent, at, shape, material)


func _tube(parent: Node3D, at: Vector3, radius: float, length: float, material: Material, sides := 10) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = length
	shape.radial_segments = sides
	shape.rings = 0
	var part := _part(parent, at, shape, material)
	part.rotation.x = PI * .5
	return part


func _part(parent: Node3D, at: Vector3, shape: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	parent.add_child(part)
	return part


func _finish(color: Color, texture: Texture2D = null) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	material.roughness = .79
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = .21
	return material
