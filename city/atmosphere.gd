extends Node

signal fog_arrived
signal day_started(day: int)
signal night_started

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


func _ready() -> void:
	sky_material = environment.sky.sky_material as ShaderMaterial
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_apply()


func _process(delta: float) -> void:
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
	var overcast := lerpf(.90, .71, sin(progress * PI)) + fog_amount * .23
	var azimuth := lerpf(-1.19, .86, progress)
	var elevation := .17 + sin(progress * PI) * .40
	var daylight := Vector3(sin(azimuth) * cos(elevation), sin(elevation), -cos(azimuth) * cos(elevation))
	var moonlight := Vector3(-.4, .63, .66).normalized()
	var direction := daylight.slerp(moonlight, night_amount)
	sun.basis = Basis.looking_at(-direction, Vector3.UP)
	sun.light_color = Color("#eadbc3").lerp(Color("#a5b4ca"), night_amount).lerp(
		Color("#ffb87a"), twilight * .53)
	sun.light_energy = lerpf(lerpf(1.77, .98, overcast), .13, night_amount) * lerpf(1.0, .45, fog_amount)

	environment.ambient_light_color = Color("#a5afb0").lerp(Color("#838fa9"), night_amount)
	environment.ambient_light_energy = lerpf(.48, .30, night_amount)
	environment.adjustment_saturation = lerpf(.83, .90, night_amount) + twilight*.055
	environment.fog_density = lerpf(.00114 + night_amount * .00042 + overcast * .00023, .012, fog_amount)
	environment.fog_light_color = Color("#919a96").lerp(Color("#303b4b"), night_amount).lerp(
		Color("#a2a7a0").lerp(Color("#4b5765"), night_amount), fog_amount)
	environment.fog_sky_affect = lerpf(.27, .96, fog_amount)
	environment.fog_height = lerpf(185.0, 112.0, fog_amount)
	environment.fog_height_density = .004 * fog_amount
	sky_material.set_shader_parameter("sun_direction", direction)
	sky_material.set_shader_parameter("overcast", overcast)
	sky_material.set_shader_parameter("night_amount", night_amount)
	sky_material.set_shader_parameter("low_fog", fog_amount)
	RenderingServer.global_shader_parameter_set("city_night", night_amount)
	RenderingServer.global_shader_parameter_set("city_low_fog", fog_amount)
