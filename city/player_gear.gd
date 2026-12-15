extends Node3D

signal appearance_changed

const GRAPPLE_CONTACT := preload("res://city/audio/grapple_contact.wav")
const Sprites := preload("res://city/ui/tool_sprites.gd")
const BUILDING_LAYER := 8
const REACH := 40.0
const SWING_ACCELERATION := 11.0
const SWING_SPEED_LIMIT := 28.0
const HARNESS_HEIGHT := 1.1
const CLIMB_SPEED := 3.6
const CEILING_CLEARANCE := 1.92
const HAND_OFFSET := Vector3(.29, -.30, -.44)
const MAX_ROPE_LENGTH := 42.0

var player: CharacterBody3D
var item := ""
var indoor := false
var lamp_on := false
var lamp: SpotLight3D
var eyes: Camera3D
var rope: MeshInstance3D
var hook_sprite: Sprite3D
var throw_origin := Vector3.ZERO
var travel := 0.0
var travel_duration := .2
var hook_body: WeakRef
var top := Vector3.ZERO
var bottom := Vector3.ZERO
var wall := Vector3.ZERO
var pending := false
var climbing := false
var overhead_climbing := false
var rope_length := 0.0
var message := ""
var anchor_audio := AudioStreamPlayer3D.new()

func _ready() -> void:
	eyes = player.get_node("Eyes") as Camera3D
	anchor_audio.stream = GRAPPLE_CONTACT
	anchor_audio.volume_db = -15.0
	anchor_audio.unit_size = 6.0
	anchor_audio.max_distance = 31.0
	anchor_audio.top_level = true
	add_child(anchor_audio)
	lamp = SpotLight3D.new()
	lamp.spot_range = 27.0
	lamp.spot_angle = 27.0
	lamp.spot_angle_attenuation = 1.7
	lamp.spot_attenuation = 1.12
	lamp.light_color = Color("#ffe8bf")
	lamp.light_energy = 2.7
	lamp.position = HAND_OFFSET
	lamp.rotation = Vector3(-.065, .086, 0)
	lamp.hide()
	eyes.add_child(lamp)
	rope = MeshInstance3D.new()
	rope.top_level = true
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 6
	cylinder.top_radius = .012
	cylinder.bottom_radius = .012
	cylinder.height = 1.0
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#a07e58")
	material.emission_enabled = true
	material.emission = Color("#5b4229")
	material.emission_energy_multiplier = .36
	cylinder.material = material
	rope.mesh = cylinder
	rope.hide()
	add_child(rope)
	hook_sprite = Sprite3D.new()
	hook_sprite.texture = Sprites.texture_for(Sprites.GRAPPLE)
	hook_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hook_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hook_sprite.pixel_size = .4 / Sprites.CELL_SIZE
	hook_sprite.top_level = true
	hook_sprite.hide()
	add_child(hook_sprite)


func equip(value: String) -> void:
	item = value
	if item != Sprites.GRAPPLE and is_deployed():
		_release()
	_update_lamp()


func set_indoor(value: bool) -> void:
	indoor = value
	if value:
		_release()


func _update_lamp() -> void:
	lamp.visible = lamp_on and item == Sprites.FLASHLIGHT


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if item == Sprites.FLASHLIGHT:
		lamp_on = not lamp_on
		_update_lamp()
		appearance_changed.emit()
	elif item == Sprites.GRAPPLE and not indoor and not player.flying and player.tram_car < 0:
		pending = true
	else:
		return
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if pending:
		pending = false
		if hook_body != null:
			_release()
		else:
			_throw(eyes.global_position, -eyes.global_basis.z)
	if hook_body == null:
		return
	if (player.flying or player.tram_car >= 0 or not is_instance_valid(hook_body.get_ref())
			or _hand_position().distance_squared_to(top) > MAX_ROPE_LENGTH * MAX_ROPE_LENGTH):
		_release()
	elif travel < 1.0:
		travel = minf(1.0, travel + delta / travel_duration)
		var point := throw_origin.lerp(top, travel)
		point.y += sin(travel * PI) * .30
		_pose_rope(point)
		if travel >= 1.0:
			rope_length = maxf(2.0, _harness_position().distance_to(top))
			message = "Rope attached"
			anchor_audio.global_position = top
			anchor_audio.play()
			player.noise_emitted.emit(top, 5.5)
	else:
		if not climbing and player.is_on_floor() and not player.flying and player.tram_car < 0:
			bottom = player.global_position + Vector3.UP * .20
			rope_length = maxf(rope_length, _harness_position().distance_to(top))
		_pose_rope(top)


func _hand_position() -> Vector3:
	return eyes.to_global(HAND_OFFSET)


func is_deployed() -> bool:
	return hook_body != null


func _harness_position() -> Vector3:
	return player.global_position + Vector3.UP * HARNESS_HEIGHT


func swing_velocity(current: Vector3, steering: Vector3, delta: float) -> Vector3:
	var offset := _harness_position() - top
	var radial := offset.normalized()
	var velocity := current + steering.slide(radial) * (SWING_ACCELERATION * delta)
	var next_offset := offset + velocity * delta
	if next_offset.length_squared() <= rope_length * rope_length:
		return velocity.limit_length(SWING_SPEED_LIMIT)
	# Remove outward speed and pull toward the arc without teleporting through walls.
	var tangent := velocity - radial * maxf(0.0, velocity.dot(radial))
	var predicted := offset + tangent * delta
	var correction := predicted.normalized() * rope_length - predicted
	return (tangent + correction / delta).limit_length(SWING_SPEED_LIMIT)


func can_swing() -> bool:
	return rope_length > 0.0 and hook_body != null and is_instance_valid(hook_body.get_ref())


func _throw(origin: Vector3, direction: Vector3) -> bool:
	var hit := _anchor_hit(origin, direction)
	if hit.is_empty() and direction.y > .08:
		var across := direction.cross(Vector3.UP).normalized()
		for adjustment in [Vector3.UP * .065, across * .055, -across * .055]:
			hit = _anchor_hit(origin, (direction + adjustment).normalized())
			if not hit.is_empty():
				break
	if hit.is_empty():
		message = "Aim the hook at a higher building surface"
		return false
	hook_body = weakref(hit.collider)
	wall = hit.normal
	top = hit.position + wall * .12
	bottom = player.global_position + Vector3.UP * .20
	throw_origin = _hand_position()
	travel = 0.0
	travel_duration = clampf(throw_origin.distance_to(top) / 100.0, .10, .32)
	_pose_rope(throw_origin + eyes.global_basis * Vector3(0.0, 0.0, -.015))
	rope.show()
	hook_sprite.show()
	appearance_changed.emit()
	return true


func _anchor_hit(origin: Vector3, direction: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + direction * REACH, 1, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if (hit.is_empty()
			or (int(hit.collider.collision_layer) & BUILDING_LAYER) == 0
			or hit.position.y < player.global_position.y + 2.0
			or (hit.normal.y < -.24 and direction.y < .94)):
		return {}
	return hit


func _pose_rope(point: Vector3) -> void:
	var hand := _hand_position()
	var axis := hand.direction_to(point)
	if axis.is_zero_approx():
		axis = Vector3.DOWN
	var reference := Vector3.RIGHT if absf(axis.dot(Vector3.FORWARD)) > .90 else Vector3.FORWARD
	var side := axis.cross(reference).normalized()
	rope.global_transform = Transform3D(
		Basis(side, axis * maxf(hand.distance_to(point), .001), side.cross(axis)), (point + hand) * .5)
	hook_sprite.global_position = point


func _release() -> void:
	hook_body = null
	rope_length = 0.0
	climbing = false
	overhead_climbing = false
	rope.hide()
	hook_sprite.hide()
	appearance_changed.emit()


func _can_climb() -> bool:
	return can_swing() and not indoor and not player.flying and player.tram_car < 0 \
		and player.global_position.y < top.y - .14


func _anchor_overhead() -> bool:
	if not _can_climb():
		return false
	var offset := top - _harness_position()
	var reach := minf(2.15, .42 + offset.y * .16)
	return offset.y > .30 and Vector2(offset.x, offset.z).length_squared() <= reach * reach


func can_grab() -> bool:
	if not _can_climb():
		return false
	var line := Geometry3D.get_closest_point_to_segment(player.global_position, bottom, top)
	return player.global_position.distance_squared_to(line) < 2.6


func climb(delta: float) -> bool:
	if (Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not Input.is_physical_key_pressed(KEY_SPACE)
			or Input.is_physical_key_pressed(KEY_SHIFT) or not _can_climb()):
		climbing = false
		overhead_climbing = false
		return false
	overhead_climbing = overhead_climbing or _anchor_overhead()
	if overhead_climbing:
		climbing = true
		_climb_to_anchor(delta)
		return true
	climbing = can_grab() and (climbing or player.velocity.length_squared() < 16.0)
	if not climbing:
		return false
	var grip := _climb_grip()
	var path := grip - bottom
	var forward := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	var progress := clampf((player.global_position - bottom).dot(path) / maxf(.001, path.length_squared()), 0.0, 1.0)
	progress = clampf(progress + forward * CLIMB_SPEED * delta / maxf(.0316, path.length()), 0.0, 1.0)
	_move_to_grip(bottom.lerp(grip, progress), delta)
	if forward > 0.0 and progress > .94 and player.global_position.distance_squared_to(grip) < .65 and wall.y >= -.24:
		_try_mantle()
	return true


func _climb_grip() -> Vector3:
	if wall.y < -.24:
		return top - Vector3.UP * CEILING_CLEARANCE
	return top + wall * .41 - Vector3.UP * .67


func _climb_to_anchor(delta: float) -> void:
	var grip := _climb_grip()
	_move_to_grip(grip, delta)
	if wall.y >= -.24 and player.global_position.distance_squared_to(grip) < .65:
		_try_mantle()


func _move_to_grip(goal: Vector3, delta: float) -> void:
	player.velocity = Vector3.ZERO
	player.move_and_collide((goal - player.global_position).limit_length(CLIMB_SPEED * delta))


func _try_mantle() -> void:
	var behind := top - Vector3(wall.x, 0, wall.z) * .85
	var ray := PhysicsRayQueryParameters3D.create(behind + Vector3.UP * 1.40,
		behind - Vector3.UP * .26, 1, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (int(hit.collider.collision_layer) & BUILDING_LAYER) == 0 or hit.normal.y < .73:
		return
	var floor: Vector3 = hit.position + Vector3.UP * .08
	if not player._can_fit_at(floor) or not player._can_fit_at(player.global_position + Vector3.UP * 1.55):
		return
	player.global_position = floor
	player.reset_physics_interpolation()
	_release()


func prompt() -> String:
	if overhead_climbing or _anchor_overhead():
		return "Hold Space  Climb   ·   Click  Release"
	if can_grab():
		return "Space + W/S  Climb   ·   Shift + Space  Swing"
	if item == Sprites.GRAPPLE and not indoor and not player.flying:
		return "WASD  Steer   ·   Click  Release" if can_swing() else ("Click  Cancel throw" if is_deployed() else "Click  Throw hook")
	if item == Sprites.FLASHLIGHT:
		return "Click  Flashlight off" if lamp_on else "Click  Flashlight on"
	return ""
