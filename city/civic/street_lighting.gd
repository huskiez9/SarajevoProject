extends Node3D

const Stock := preload("res://city/civic/black_market_stock.gd")

const Art := preload("res://city/art.gd")
const DATA := preload("res://city/civic/street_lamps.json")
const GLASS_SHADER := preload("res://city/civic/lamp_glass.gdshader")
const MAX_ACTIVE_LIGHTS := 20
const ACTIVE_RADIUS := 145.0
const LIGHT_RANGE := 19.0
const LAMPLIGHT_DOT := .61566
const CUT_DURATION := 24.0
const RESET_DURATION := 16.0
const INTERACT_DISTANCE := 2.3
const CONTROLLED_LAMPS := [
	Vector2(376.88, -17.92), # Inat kuća
	Vector2(-330.70, -115.64), # Cathedral
	Vector2(334.84, -74.73), # Vijećnica
	Vector2(-708.99, 98.22), # National Theatre
]

class LampSwitch:
	var panel: Node3D
	var pilot: StandardMaterial3D
	var bulb: ShaderMaterial
	var remaining := 0.0
	var ready_in := 0.0

var tile_size: int
var atmosphere: Node
var player: CharacterBody3D
var switches: Dictionary[Vector2i, LampSwitch] = {}
var player_in_lamplight := false
var sample_time := 0.0
var active_switch: LampSwitch
var cut_requested := false
var lamps: Array[SpotLight3D] = []
var glass: ShaderMaterial
var refresh := 0.0
var active_limit := MAX_ACTIVE_LIGHTS


func _ready() -> void:
	glass = ShaderMaterial.new()
	glass.shader = GLASS_SHADER
	for i in MAX_ACTIVE_LIGHTS:
		var lamp := SpotLight3D.new()
		lamp.light_color = Color("#ffc17c")
		lamp.spot_range = LIGHT_RANGE
		lamp.spot_angle = 55.0
		lamp.spot_angle_attenuation = 1.35
		lamp.spot_attenuation = 1.36
		lamp.light_specular = .15
		lamp.shadow_enabled = false
		lamp.hide()
		lamps.append(lamp)
		add_child(lamp)


	for key: Vector2 in CONTROLLED_LAMPS:
		switches[_lamp_key(key.x, key.y)] = LampSwitch.new()


func add_district(district: Node3D, coord: Vector2i) -> void:
	var rows: Array = _rows(coord)
	if rows.is_empty():
		return
	var poles: Array[Transform3D] = []
	var fixtures: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	for row: Array in rows:
		var foot := Vector3(row[0], row[1], row[2])
		var direction := Basis(Vector3.UP, row[3])
		var height: float = row[4]
		var arm := _arm(height)
		var head := foot + Vector3.UP * height + direction.z * arm
		poles.append(Transform3D(Basis.from_scale(Vector3(.14, height, .14)), foot + Vector3.UP * height * .5))
		poles.append(Transform3D(Basis.from_scale(Vector3(.27, .43, .27)), foot + Vector3.UP * .17))
		fixtures.append(Transform3D(direction * Basis.from_scale(Vector3(.08, .08, arm)),
			foot + Vector3.UP * height + direction.z * arm * .5))
		fixtures.append(Transform3D(direction * Basis.from_scale(Vector3(.31, .17, .44)), head))
		var bulb_pose := Transform3D(direction * Basis.from_scale(Vector3(.24, .079, .35)), head - Vector3.UP * .097)
		var key := _lamp_key(foot.x, foot.z)
		if switches.has(key):
			_add_switch(district, switches[key], foot, direction.z, bulb_pose)
		else:
			bulbs.append(bulb_pose)
	var pole := CylinderMesh.new()
	pole.radial_segments = 7
	pole.rings = 0
	pole.height = 1.0
	pole.top_radius = .43
	pole.bottom_radius = .50
	_batch(district, pole, Art.paint("StreetIron"), poles)
	_batch(district, BoxMesh.new(), Art.paint("StreetIron"), fixtures)
	_batch(district, BoxMesh.new(), glass, bulbs)


func set_active_limit(value: int) -> void:
	active_limit = clampi(value, 0, lamps.size())
	for index in range(active_limit, lamps.size()):
		lamps[index].hide()
	refresh = 0.0


func _process(delta: float) -> void:
	refresh -= delta
	if refresh > 0.0:
		return
	refresh = .24
	var energy := smoothstep(.12, .86, float(atmosphere.night_amount)) * 2.45
	var camera := get_viewport().get_camera_3d()
	if energy < .015 or camera == null:
		for lamp: SpotLight3D in lamps:
			lamp.hide()
		return
	var here := camera.global_position
	var tile := Vector2i(floori(here.x / tile_size), floori(here.z / tile_size))
	var candidates: Array[Array] = []
	for x in range(tile.x - 1, tile.x + 2):
		for z in range(tile.y - 1, tile.y + 2):
			for row: Array in _rows(Vector2i(x, z)):
				var at := Vector3(row[0], row[1] + float(row[4]), row[2])
				var distance := here.distance_squared_to(at)
				if distance < ACTIVE_RADIUS * ACTIVE_RADIUS and not _lamp_cut(row):
					candidates.append([distance, at, row[3], row[4]])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var visible_count := mini(candidates.size(), active_limit)
	for index in visible_count:
		var row: Array = candidates[index]
		var toward := Basis(Vector3.UP, row[2]).z
		var lamp := lamps[index]
		lamp.global_position = row[1] + toward * _arm(row[3]) - Vector3.UP * .18
		lamp.look_at(lamp.global_position + Vector3.DOWN + toward * .24)
		lamp.light_energy = energy * 1.20 * lerpf(1.0, .55,
			smoothstep(ACTIVE_RADIUS * .65, ACTIVE_RADIUS, sqrt(row[0])))
		lamp.show()
	for index in range(visible_count, lamps.size()):
		lamps[index].hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_R and event.pressed and not event.echo \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not player.gear.is_deployed() and Stock.weapon_kind(player.gear.item).is_empty():
		cut_requested = true
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not atmosphere.is_night():
		for control: LampSwitch in switches.values():
			if control.ready_in > 0.0:
				control.remaining = 0.0
				control.ready_in = 0.0
				_update_switch_visual(control)
				refresh = 0.0
		cut_requested = false
		active_switch = null
		player_in_lamplight = false
		sample_time = 0.0
		return
	for control: LampSwitch in switches.values():
		var was_cut := control.remaining > 0.0
		var was_resetting := control.ready_in > 0.0
		control.remaining = maxf(0.0, control.remaining - delta)
		control.ready_in = maxf(0.0, control.ready_in - delta)
		if was_cut != (control.remaining > 0.0) or was_resetting != (control.ready_in > 0.0):
			_update_switch_visual(control)
			refresh = 0.0
			sample_time = 0.0
	if not tracks_player_exposure():
		cut_requested = false
		active_switch = null
		player_in_lamplight = false
		sample_time = 0.0
		return
	sample_time -= delta
	if sample_time <= 0.0 or cut_requested:
		active_switch = _find_switch()
		if cut_requested and active_switch != null and active_switch.ready_in <= 0.0:
			active_switch.remaining = CUT_DURATION
			active_switch.ready_in = CUT_DURATION + RESET_DURATION
			_update_switch_visual(active_switch)
			refresh = 0.0
		var target := player.global_position + Vector3.UP * (.8 if player.sneaking else 1.15)
		player_in_lamplight = player.gear.lamp_exposes_player() or is_lamplit(target)
		sample_time = .12
	cut_requested = false


func tracks_player_exposure() -> bool:
	return is_instance_valid(player) and player.ground_available and not player.flying and player.tram_car < 0 \
		and is_instance_valid(player.gear) and not player.gear.indoor and atmosphere.is_night()


func switch_prompt() -> String:
	if player.gear.is_deployed() or not Stock.weapon_kind(player.gear.item).is_empty() or active_switch == null:
		return ""
	if active_switch.remaining > 0.0:
		return "Lamp dark · %ds" % ceili(active_switch.remaining)
	if active_switch.ready_in > 0.0:
		return "Lamp resetting · %ds" % ceili(active_switch.ready_in)
	return "R  Cut street lamp"


func _find_switch() -> LampSwitch:
	var space := get_world_3d().direct_space_state
	var eye := player.global_position + Vector3.UP * 1.15
	var closest := INTERACT_DISTANCE ** 2
	var selected: LampSwitch
	for control: LampSwitch in switches.values():
		if not is_instance_valid(control.panel):
			continue
		var at := control.panel.global_position
		var distance := eye.distance_squared_to(at)
		if distance >= closest:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, at, 1, [player.get_rid()])
		if space.intersect_ray(ray).is_empty():
			closest = distance
			selected = control
	return selected


func is_lamplit(at: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var tile := Vector2i(floori(at.x / tile_size), floori(at.z / tile_size))
	var excluded: Array[RID] = []
	if is_instance_valid(player):
		excluded.append(player.get_rid())
	for x in range(tile.x - 1, tile.x + 2):
		for z in range(tile.y - 1, tile.y + 2):
			for row: Array in _rows(Vector2i(x, z)):
				var height: float = row[4]
				var mount := Vector3(row[0], row[1] + height, row[2])
				if mount.distance_squared_to(at) > (LIGHT_RANGE + 1.2) ** 2 or _lamp_cut(row):
					continue
				var toward := Basis(Vector3.UP, row[3]).z
				var head := mount + toward * _arm(height) - Vector3.UP * .18
				var beam := at - head
				if beam.length_squared() > LIGHT_RANGE ** 2 or beam.normalized().dot((Vector3.DOWN + toward * .24).normalized()) < LAMPLIGHT_DOT:
					continue
				var ray := PhysicsRayQueryParameters3D.create(head, at, 1, excluded)
				if space.intersect_ray(ray).is_empty():
					return true
	return false


func _lamp_key(x: float, z: float) -> Vector2i:
	return Vector2i(roundi(x * 100.0), roundi(z * 100.0))


func _lamp_cut(row: Array) -> bool:
	var key := _lamp_key(row[0], row[2])
	return switches.has(key) and switches[key].remaining > 0.0


func _add_switch(district: Node3D, control: LampSwitch, foot: Vector3, toward: Vector3, bulb_pose: Transform3D) -> void:
	var panel := Node3D.new()
	panel.name = "LampRelay"
	panel.position = foot + Vector3.UP * 1.06
	district.add_child(panel)
	panel.rotation.y = atan2(toward.x, toward.z)
	var shell := Art.paint("StreetIron")
	_detail_mesh(panel, Vector3(0, 0, .10), Vector3(.26, .36, .16), shell)
	_detail_mesh(panel, Vector3(0, -.015, .188), Vector3(.17, .22, .025), Art.paint("Copper"))
	var pilot := StandardMaterial3D.new()
	pilot.emission_enabled = true
	_detail_mesh(panel, Vector3(0, .07, .206), Vector3(.055, .035, .020), pilot)
	var badge := Label3D.new()
	badge.text = "RASVJETA"
	badge.pixel_size = .00095
	badge.font_size = 20
	badge.position = Vector3(0, -.055, .209)
	panel.add_child(badge)
	var bulb := MeshInstance3D.new()
	bulb.mesh = BoxMesh.new()
	bulb.transform = bulb_pose
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tint := glass.duplicate() as ShaderMaterial
	bulb.material_override = tint
	district.add_child(bulb)
	control.panel = panel
	control.pilot = pilot
	control.bulb = tint
	_update_switch_visual(control)


func _detail_mesh(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var piece := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	piece.mesh = shape
	piece.position = at
	piece.material_override = material
	parent.add_child(piece)


func _update_switch_visual(control: LampSwitch) -> void:
	if not is_instance_valid(control.panel):
		return
	control.bulb.set_shader_parameter("relay_closed", control.remaining <= 0.0)
	var color := Color("#c18445")
	if control.remaining > 0.0:
		color = Color("#754930")
	elif control.ready_in > 0.0:
		color = Color("#b45c43")
	control.pilot.albedo_color = color
	control.pilot.emission = color
	control.pilot.emission_energy_multiplier = .6 if atmosphere.is_night() else .1


func _rows(coord: Vector2i) -> Array:
	return DATA.data.get("%d_%d" % [coord.x, coord.y], [])


func _arm(height: float) -> float:
	return .48 if height < 5.0 else 1.02


func _batch(parent: Node3D, mesh: PrimitiveMesh, material: Material, poses: Array[Transform3D]) -> void:
	mesh.material = material
	if poses.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = poses.size()
	for i in poses.size():
		instances.set_instance_transform(i, poses[i])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = instances
	batch.visibility_range_end = 900.0
	if material == glass:
		batch.name = "StreetlampEmitters"
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)
