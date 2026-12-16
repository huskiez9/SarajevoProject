extends CharacterBody3D

const Cape := preload("res://city/ui/cape_edges.gd")
const Stock := preload("res://city/civic/black_market_stock.gd")

signal noise_emitted(origin: Vector3, radius: float)

const WALK_SPEED := 4.2
const SNEAK_SPEED := 2.05
const RUN_SPEED := 6.5
const JUMP_SPEED := 4.0
const JUMP_BUFFER := .14
const LEDGE_GRACE := .10
const FLY_SPEED := 25.0
const FAST_FLY_SPEED := 100.0
const MOUSE_SENSITIVITY := 0.0025
const SNEAK_NOISE := 2.4
const WALK_NOISE := 6.0
const RUN_NOISE := 11.0
const PEBBLE_NOISE := 12.5
const PEBBLE_COOLDOWN := 1.3
const FOOTSTEP := preload("res://city/audio/street_footstep.wav")
const LANDING := preload("res://city/audio/street_landing.wav")
const PEBBLE_CLACK := preload("res://city/audio/pebble_clack.wav")

@export var fall_limit := -6.0
var river_motion: RefCounted
var gear: Node
var ground_available := true
var flying := false
var flight_toggle_requested := false
var takeoff_position := Vector3.ZERO
var tram: Node3D
var tram_car := -1
var tram_heading := 0.0
var request_board := false
var request_exit := false
var tram_prompt := ""
var called_stop := -1
var stride_phase := 0.0
var stride_strength := 0.0
var sprinting := false
var sneaking := false
var sneak_eye_drop := 0.0
var stride_speed := 0.0
var jump_buffer := 0.0
var ledge_grace := 0.0
var jump_held := false
var carries_swing_momentum := false
var footstep_distance := 0.0
var footfall_scale := 1.0
var footstep_player: AudioStreamPlayer
var pebble_player: AudioStreamPlayer3D
var pebble: MeshInstance3D
var pebble_velocity := Vector3.ZERO
var pebble_life := 0.0
var pebble_cooldown := 0.0
var pebble_requested := false
var cape := Cape.new()
var cape_turn := 0.0
var glide_pitch := 0.0
var gliding := false
var air_peak := 0.0
var grip_requested := false
var gripped := false
var grip_normal := Vector3.ZERO
var grip_delay := 0.0
var grip_jump_buffer := 0.0

@onready var rest_eye_position: Vector3 = $Eyes.position
@onready var rest_fov: float = $Eyes.fov

@onready var eyes: Camera3D = $Eyes
@onready var spawn: Vector3 = position

func _ready() -> void:
	eyes.add_child(cape)
	air_peak = global_position.y
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	footstep_player = AudioStreamPlayer.new()
	add_child(footstep_player)
	pebble_player = AudioStreamPlayer3D.new()
	pebble_player.stream = PEBBLE_CLACK
	pebble_player.unit_size = 4.0
	pebble_player.max_distance = 24.0
	pebble_player.top_level = true
	add_child(pebble_player)
	pebble = MeshInstance3D.new()
	var stone := SphereMesh.new()
	stone.radius = .035
	stone.height = .053
	stone.radial_segments = 5
	stone.rings = 3
	var stone_material := StandardMaterial3D.new()
	stone_material.albedo_color = Color("#8a8171")
	stone_material.roughness = 1.0
	stone.material = stone_material
	pebble.mesh = stone
	pebble.top_level = true
	pebble.hide()
	add_child(pebble)

func _process(delta: float) -> void:
	var blend := 1.0 - exp(-delta * 9.0)
	var look_pitch := clampf(eyes.rotation.x - glide_pitch, -1.5, 1.5)
	glide_pitch = maxf(-1.5 - look_pitch, lerpf(glide_pitch, -.20 if gliding else 0.0, blend))
	eyes.rotation.x = look_pitch + glide_pitch
	cape.pose(delta, gliding, cape_turn)
	cape_turn = 0.0
	stride_strength = lerpf(stride_strength, clampf(stride_speed / WALK_SPEED, 0.0, 1.25), blend)
	stride_phase = fmod(stride_phase + delta * stride_speed * 1.65, TAU)
	var sway := sin(stride_phase) * stride_strength
	var rise := cos(stride_phase * 2.0) * stride_strength
	sneak_eye_drop = lerpf(sneak_eye_drop,.29 if sneaking else 0.0,blend)
	eyes.position = rest_eye_position + Vector3(.015*sway,.024*rise-sneak_eye_drop,0)
	eyes.fov = lerpf(eyes.fov, rest_fov + (-5.0 if sneaking else (4.0 if sprinting else 0.0)), blend)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.physical_keycode == KEY_Q and not flying and tram_car < 0:
			grip_requested = true
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_C and not flying and tram_car < 0:
			sneaking = not sneaking
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_G and not flying and tram_car < 0:
			pebble_requested = true
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_F and not flying and tram_car < 0:
			request_board = true
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_H and tram_car >= 0:
			request_exit = true
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and (
			event.keycode in [KEY_SLASH, KEY_KP_DIVIDE] or event.physical_keycode == KEY_SLASH
			or event.unicode == 47):
		flight_toggle_requested = tram_car < 0 and (not is_instance_valid(gear) or not gear.indoor)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		cape_turn += -event.relative.x * MOUSE_SENSITIVITY
		var look_pitch := clampf(eyes.rotation.x - glide_pitch - event.relative.y * MOUSE_SENSITIVITY, -1.5, 1.5)
		glide_pitch = maxf(-1.5 - look_pitch, glide_pitch)
		eyes.rotation.x = look_pitch + glide_pitch

func _physics_process(delta: float) -> void:
	stride_speed = 0.0
	sprinting = false
	gliding = false
	grip_delay = maxf(0.0, grip_delay - delta)
	grip_jump_buffer = maxf(0.0, grip_jump_buffer - delta)
	var jump_down := Input.is_physical_key_pressed(KEY_SPACE)
	var jump_pressed := jump_down and not jump_held
	jump_held = jump_down
	jump_buffer = maxf(0.0, jump_buffer - delta)
	ledge_grace = maxf(0.0, ledge_grace - delta)
	pebble_cooldown = maxf(0.0, pebble_cooldown - delta)
	_advance_pebble(delta)
	if pebble_requested:
		pebble_requested = false
		if ground_available and is_on_floor() and not flying and tram_car < 0:
			_throw_pebble()
	if not ground_available:
		velocity = Vector3.ZERO
		return
	if _update_tram():
		gripped = false
		grip_requested = false
		air_peak = global_position.y
		carries_swing_momentum = false
		return
	if flight_toggle_requested:
		flight_toggle_requested = false
		_toggle_flight()
	if flying:
		gripped = false
		grip_requested = false
		air_peak = global_position.y
		carries_swing_momentum = false
		_fly(delta)
		return
	if _wall_grip(jump_pressed):
		return
	if is_instance_valid(gear) and gear.reel(delta):
		carries_swing_momentum = true
		return
	if is_instance_valid(gear) and gear.climb(delta):
		carries_swing_momentum = false
		return

	var direction := basis * _movement_input().normalized()
	if river_motion:
		var water: Dictionary = river_motion.sample(self)
		if not water.is_empty():
			air_peak = global_position.y
			carries_swing_momentum = false
			var paddle := Input.is_physical_key_pressed(KEY_V)
			river_motion.advance(self, water, direction, delta, paddle)
			if paddle and is_on_wall() and not direction.is_zero_approx():
				_climb_bank(water.height, direction)
			return

	if position.y < fall_limit:
		carries_swing_momentum = false
		position = spawn
		reset_stealth_motion()
		velocity = Vector3.ZERO
		reset_physics_interpolation()
		return

	var was_grounded := is_on_floor()
	if was_grounded:
		ledge_grace = LEDGE_GRACE
	else:
		velocity += get_gravity() * delta
	if jump_pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		jump_buffer = JUMP_BUFFER
	_consume_jump()

	if was_grounded:
		air_peak = global_position.y
	else:
		air_peak = maxf(air_peak, global_position.y)
	if not was_grounded and velocity.y < -1.0 and air_peak - global_position.y > 1.8 \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_physical_key_pressed(KEY_ALT) \
			and (not is_instance_valid(gear) or (not gear.indoor and not gear.can_swing())):
		_glide(direction, delta)
		return

	var speed := SNEAK_SPEED if sneaking else (RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED)
	if (not was_grounded or velocity.y > 0.0) and is_instance_valid(gear) and gear.can_swing():
		if was_grounded:
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
		velocity = gear.swing_velocity(velocity, direction, delta)
		carries_swing_momentum = true
	elif carries_swing_momentum and not was_grounded:
		var horizontal := Vector3(velocity.x, 0.0, velocity.z)
		horizontal = (horizontal + direction * 2.0 * delta).limit_length(28.0)
		velocity.x = horizontal.x
		velocity.z = horizontal.z
	else:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	var impact_speed := maxf(0.0, -velocity.y)
	move_and_slide()
	if is_on_floor():
		carries_swing_momentum = false
		var actual := get_real_velocity()
		stride_speed = Vector2(actual.x, actual.z).length()
		sprinting = speed == RUN_SPEED and stride_speed > WALK_SPEED
	_update_footsteps(delta, was_grounded, impact_speed)
	if was_grounded and is_on_wall() and not direction.is_zero_approx() and velocity.y <= 0.0:
		_step_over_curb(direction * speed * delta)

func _wall_grip(jump_pressed: bool) -> bool:
	if not gripped and not grip_requested:
		return false
	var attempt := grip_requested
	grip_requested = false
	if is_instance_valid(gear) and gear.indoor:
		gripped = false
		return false
	var forward := -global_basis.z if not gripped else -grip_normal
	var at := global_position + Vector3.UP * .88
	var ray := PhysicsRayQueryParameters3D.create(at, at + forward * .82, 1, [get_rid()])
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if wall.is_empty() or absf(wall.normal.y) > .29:
		gripped = false
		return false
	if not gripped:
		if not attempt or grip_delay > 0.0:
			return false
		gripped = true
		grip_delay = .5
		grip_jump_buffer = 0.0
		if is_instance_valid(gear) and gear.is_deployed():
			gear._release()
		grip_normal = wall.normal
		velocity = Vector3.ZERO
		jump_buffer = 0.0
		return true
	if jump_pressed:
		grip_jump_buffer = JUMP_BUFFER
	if grip_jump_buffer > 0.0 and grip_delay <= 0.0:
		gripped = false
		grip_jump_buffer = 0.0
		velocity = Vector3.UP * 5.75 + grip_normal * 2.15
		carries_swing_momentum = true
		move_and_slide()
	else:
		velocity = Vector3.ZERO
	return true


func _glide(direction: Vector3, delta: float) -> void:
	gliding = true
	var forward := -global_basis.z
	var heading := (forward + direction * .43).normalized()
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(heading * 11.8, 20.0 * delta)
	velocity = horizontal + Vector3.UP * move_toward(velocity.y, -3.25, 23.0 * delta)
	carries_swing_momentum = true
	move_and_slide()
	if is_on_floor():
		gliding = false
		carries_swing_momentum = false


func _consume_jump() -> void:
	if jump_buffer <= 0.0 or ledge_grace <= 0.0:
		return
	jump_buffer = 0.0
	ledge_grace = 0.0
	velocity.y = JUMP_SPEED


func _update_footsteps(delta: float, was_grounded: bool, impact_speed: float) -> void:
	if not is_on_floor():
		footstep_distance = 0.0
		return
	if not was_grounded and impact_speed > 3.0:
		footstep_distance = 0.0
		var intensity := smoothstep(3.0, 10.0, impact_speed)
		_play_footfall(LANDING, lerpf(5.5, 12.0, intensity), lerpf(-19.0, -8.0, intensity))
		return
	if stride_speed < .3:
		footstep_distance = 0.0
		return
	footstep_distance += stride_speed * delta
	var spacing := .95 if sneaking else (1.65 if sprinting else 1.36)
	if footstep_distance < spacing:
		return
	footstep_distance -= spacing
	var radius := SNEAK_NOISE if sneaking else (RUN_NOISE if sprinting else WALK_NOISE)
	_play_footfall(FOOTSTEP, radius, -30.0 if sneaking else (-14.0 if sprinting else -21.0))


func _play_footfall(sound: AudioStream, radius: float, volume: float) -> void:
	footstep_player.stream = sound
	footstep_player.volume_db = volume + linear_to_db(footfall_scale)
	footstep_player.pitch_scale = randf_range(.90, 1.10)
	footstep_player.play()
	noise_emitted.emit(global_position, radius * footfall_scale)


func _throw_pebble() -> bool:
	if pebble_cooldown > 0.0 or pebble_life > 0.0:
		return false
	var aim := -eyes.global_basis.z
	aim.y = clampf(aim.y, -.48, .38)
	pebble.global_position = eyes.global_position - Vector3.UP * .19
	pebble_velocity = aim.normalized() * (18.0 if gear.carries(Stock.SLING) else 11.5) + Vector3.UP * 1.0
	pebble_cooldown = PEBBLE_COOLDOWN
	pebble_life = 1.8
	pebble.show()
	return true


func _advance_pebble(delta: float) -> void:
	if pebble_life <= 0.0:
		return
	pebble_life -= delta
	pebble_velocity += get_gravity() * delta
	var from := pebble.global_position
	var destination := from + pebble_velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, destination, collision_mask | 2, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var position_at_impact: Vector3 = hit.position + hit.normal * .075
		pebble.hide()
		pebble_life = 0.0
		pebble_player.global_position = position_at_impact
		pebble_player.volume_db = -9.0
		pebble_player.pitch_scale = randf_range(.90, 1.12)
		pebble_player.play()
		var radius := 4.0 if (hit.collider.collision_layer & 2) != 0 else PEBBLE_NOISE
		if gear.carries(Stock.SLING):
			radius *= 1.45
		noise_emitted.emit(position_at_impact, radius)
	elif pebble_life <= 0.0:
		pebble.hide()
	else:
		pebble.global_position = destination


func reset_stealth_motion() -> void:
	gripped = false
	grip_requested = false
	grip_delay = 0.0
	grip_jump_buffer = 0.0
	gliding = false
	eyes.rotation.x -= glide_pitch
	glide_pitch = 0.0
	cape_turn = 0.0
	cape.clear_pose()
	air_peak = global_position.y
	jump_buffer = 0.0
	ledge_grace = 0.0
	footstep_distance = 0.0
	pebble_requested = false
	pebble_life = 0.0
	pebble.hide()
	pebble_player.stop()


func _update_tram() -> bool:
	if not is_instance_valid(tram):
		return false
	if tram_car >= 0:
		var last_stop: bool = not tram.service_open() and tram.docked_at[tram_car] >= 0
		if request_exit or last_stop:
			var exit: Dictionary = tram.safe_exit(tram_car,self)
			if not exit.is_empty():
				global_position = exit.position
				velocity = Vector3.UP*2.5
				tram_car = -1
				request_exit = false
				tram_prompt = ""
				reset_physics_interpolation()
				return true
		global_position = tram.ride_position(tram_car)
		var heading: float = tram.ride_heading(tram_car)
		rotate_y(wrapf(heading-tram_heading,-PI,PI))
		tram_heading = heading
		tram_prompt = "Waiting for a safe place to hop off" if request_exit else tram.ride_status(tram_car)
		return true
	if flying or not tram.service_open():
		called_stop = -1
		tram_prompt = ""
		request_board = false
		return false
	var car: int = tram.boarding_car(global_position)
	var stop: int = tram.waiting_stop(global_position)
	if stop != called_stop:
		called_stop = -1
	if car >= 0:
		tram_prompt = "F  Board tram 3"
	elif stop >= 0:
		tram_prompt = "Waiting for tram 3" if called_stop == stop else "F  Call tram 3"
	else:
		tram_prompt = ""
	if not request_board:
		return false
	request_board = false
	if car < 0:
		if stop >= 0 and tram.call_tram(stop, global_position):
			called_stop = stop
		return false
	called_stop = -1
	tram_car = car
	sneaking = false
	tram_heading = tram.ride_heading(car)
	rotation.y = tram_heading
	global_position = tram.ride_position(car)
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	tram_prompt = tram.ride_status(car)
	return true

func _movement_input() -> Vector3:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return Vector3.ZERO
	return Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		0.0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)

func _fly(delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var rise := float(Input.is_physical_key_pressed(KEY_PAGEUP)) - float(Input.is_physical_key_pressed(KEY_PAGEDOWN))
	var direction := eyes.global_basis * _movement_input() + Vector3.UP * rise
	var speed := FAST_FLY_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else FLY_SPEED
	global_position += direction.normalized() * speed * delta

func _toggle_flight() -> void:
	flying = not flying
	sneaking = false
	velocity = Vector3.ZERO
	if flying:
		takeoff_position = global_position
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		global_position = _flight_landing()
		reset_physics_interpolation()

func _flight_landing() -> Vector3:
	if river_motion and not river_motion.sample(self).is_empty() and _can_fit_at(global_position):
		return global_position
	var origin := global_position + Vector3.UP * 0.25
	var bottom := Vector3(origin.x, fall_limit - 1.0, origin.z)
	if origin.y <= bottom.y:
		return takeoff_position
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(origin, bottom, collision_mask | 2, [get_rid()])
	ray.hit_back_faces = false
	var surface := space.intersect_ray(ray)
	if surface.is_empty() or surface.normal.dot(Vector3.UP) < cos(floor_max_angle):
		return takeoff_position
	var landing: Vector3 = surface.position + Vector3.UP * 0.12
	return landing if _can_fit_at(landing) else takeoff_position

func land_fast_travel(location: Vector3) -> void:
	reset_stealth_motion()
	sneaking = false
	flying = false
	flight_toggle_requested = false
	tram_car = -1
	request_board = false
	request_exit = false
	called_stop = -1
	tram_prompt = ""
	carries_swing_momentum = false
	ground_available = true
	velocity = Vector3.ZERO
	global_position = location
	air_peak = location.y
	reset_physics_interpolation()


func _can_fit_at(location: Vector3) -> bool:
	var capsule := $Capsule as CollisionShape3D
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = capsule.shape
	clearance.transform = capsule.global_transform.translated(location - global_position)
	clearance.collision_mask = collision_mask
	clearance.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(clearance, 1).is_empty()

func _step_over_curb(forward: Vector3) -> void:
	const MAX_STEP := 0.24
	var lift := Vector3.UP * MAX_STEP
	if test_move(global_transform, lift):
		return
	var raised := global_transform.translated(lift)
	if test_move(raised, forward):
		return
	var advanced := raised.translated(forward)
	var contact := KinematicCollision3D.new()
	if test_move(advanced, Vector3.DOWN * (MAX_STEP + 0.08), contact):
		if contact.get_normal().dot(Vector3.UP) >= cos(floor_max_angle):
			global_position = advanced.origin + contact.get_travel()
			apply_floor_snap()

func _climb_bank(surface: float, forward: Vector3) -> void:
	var ahead := global_position + forward * .95
	var from := Vector3(ahead.x, surface + 1.65, ahead.z)
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 1.55, 1)
	query.exclude = [get_rid()]
	var bank := get_world_3d().direct_space_state.intersect_ray(query)
	if bank.is_empty() or bank.normal.dot(Vector3.UP) < .70:
		return
	var landing := Vector3(ahead.x, bank.position.y + .075, ahead.z)
	var lift := Vector3.UP * (landing.y - global_position.y)
	if test_move(global_transform, lift):
		return
	var raised := global_transform.translated(lift)
	if not test_move(raised, landing - raised.origin):
		global_position = landing
		velocity.y = 0.0
		apply_floor_snap()
