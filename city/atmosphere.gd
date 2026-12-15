extends Node

signal fog_arrived
signal day_started(day: int)
signal night_started

const DAY_BED := preload("res://city/audio/sarajevo_day_bed.wav")
const NIGHT_BED := preload("res://city/audio/sarajevo_night_bed.wav")
const DAY_LENGTH := 180.0
const MIST_LENGTH := 120.0
const NIGHT_START := DAY_LENGTH + MIST_LENGTH
const NIGHT_LENGTH := 420.0
const CYCLE_LENGTH := NIGHT_START + NIGHT_LENGTH
const TWILIGHT := 17.0
const MIST_RAMP := 16.0
const MIST_CLEAR := 32.0
const LIGHTING_STEP := 1.0 / 12.0

var environment: Environment
var sun: DirectionalLight3D
var running := false
var elapsed := 0.0
var night_amount := 0.0
var fog_amount := 0.0
var day_number := 1
var lighting_refresh := 0.0
var sky_material: ShaderMaterial
var day_bed: AudioStreamPlayer
var night_bed: AudioStreamPlayer
var day_gain := 0.0
var night_gain := 0.0


func _ready() -> void:
	sky_material = environment.sky.sky_material as ShaderMaterial
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	day_bed = _loop_player(DAY_BED)
	night_bed = _loop_player(NIGHT_BED)
	_apply()


func _loop_player(source: AudioStreamWAV) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var loop := source.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	player.stream = loop
	player.volume_db = -80.0
	add_child(player)
	player.play()
	return player


func _mix_ambience(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var outdoors := camera != null and camera.environment == null
	var gain := (1.0 if outdoors else .28) if running else 0.0
	var wind := maxf(night_amount, fog_amount * .78)
	day_gain = move_toward(day_gain, gain * (1.0 - wind) * .30, delta * .35)
	night_gain = move_toward(night_gain, gain * wind * .32, delta * .35)
	day_bed.volume_db = linear_to_db(maxf(.0001, day_gain))
	night_bed.volume_db = linear_to_db(maxf(.0001, night_gain))


func _process(delta: float) -> void:
	_mix_ambience(delta)
	if running:
		_advance_clock(delta)
		lighting_refresh -= delta
		if lighting_refresh <= 0.0:
			lighting_refresh = LIGHTING_STEP
			_apply()


func _advance_clock(delta: float) -> void:
	var previous := elapsed
	elapsed += delta
	if elapsed >= CYCLE_LENGTH:
		day_number += floori(elapsed / CYCLE_LENGTH)
		elapsed = fposmod(elapsed, CYCLE_LENGTH)
		previous = 0.0
		day_started.emit(day_number)
	if previous < DAY_LENGTH and is_mist():
		fog_arrived.emit()
	if previous < NIGHT_START and is_night():
		night_started.emit()


func is_mist() -> bool:
	return elapsed >= DAY_LENGTH and elapsed < NIGHT_START


func is_night() -> bool:
	return elapsed >= NIGHT_START


func _apply() -> void:
	var mist_age := elapsed - DAY_LENGTH
	var since_dusk := elapsed - NIGHT_START
	fog_amount = smoothstep(0.0, MIST_RAMP, mist_age) * (1.0 - smoothstep(0.0, MIST_CLEAR, since_dusk))
	night_amount = 0.0 if since_dusk < 0.0 else (
		smoothstep(0.0, TWILIGHT, since_dusk) *
		(1.0 - smoothstep(NIGHT_LENGTH - TWILIGHT, NIGHT_LENGTH, since_dusk)))
	var twilight := maxf(4.0 * night_amount * (1.0 - night_amount), fog_amount * .28)
	var progress := clampf(elapsed / DAY_LENGTH, 0.0, 1.0)
	# A broad cloud bank passes over the city between morning and late afternoon.
	var overcast := clampf(lerpf(.96, .78, sin(progress * PI)) + fog_amount * .19, 0.0, 1.0)
	var azimuth := lerpf(-1.19, .86, progress)
	var elevation := .17 + sin(progress * PI) * .40
	var daylight := Vector3(sin(azimuth) * cos(elevation), sin(elevation), -cos(azimuth) * cos(elevation))
	var moonlight := Vector3(-.4, .63, .66).normalized()
	var direction := daylight.slerp(moonlight, night_amount)
	sun.basis = Basis.looking_at(-direction, Vector3.UP)
	sun.light_color = Color("#dfd7c3").lerp(Color("#96a7bd"), night_amount).lerp(
		Color("#c9a67e"), twilight * .38)
	sun.light_energy = lerpf(lerpf(1.55, .86, overcast), .15, night_amount) * lerpf(1.0, .45, fog_amount)

	environment.ambient_light_color = Color("#acaeaa").lerp(Color("#87929d"), night_amount)
	environment.ambient_light_energy = lerpf(.48, .34, night_amount)
	environment.adjustment_saturation = lerpf(.78, .83, night_amount) - fog_amount * .09
	environment.fog_density = lerpf(.00136 + night_amount * .0010 + overcast * .00024, .0138, fog_amount)
	environment.fog_light_color = Color("#858982").lerp(Color("#303a46"), night_amount).lerp(
		Color("#98958a").lerp(Color("#5d646a"), night_amount), fog_amount)
	environment.fog_sky_affect = lerpf(.36, .98, fog_amount)
	environment.fog_height = lerpf(165.0, 100.0, fog_amount)
	environment.fog_height_density = .004 * fog_amount
	sky_material.set_shader_parameter("sun_direction", direction)
	sky_material.set_shader_parameter("overcast", overcast)
	sky_material.set_shader_parameter("night_amount", night_amount)
	sky_material.set_shader_parameter("low_fog", fog_amount)
	RenderingServer.global_shader_parameter_set("city_night", night_amount)
	RenderingServer.global_shader_parameter_set("city_low_fog", fog_amount)
