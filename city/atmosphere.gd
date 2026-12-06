extends Node

signal fog_arrived

const DAY_LENGTH := 180.0
const NIGHT_LENGTH := 420.0
const CYCLE_LENGTH := DAY_LENGTH + NIGHT_LENGTH
const TWILIGHT := 17.0
const FOG_EVERY_DAYS := 3
const FOG_EDGE := 14.0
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
	elapsed += delta
	if elapsed < CYCLE_LENGTH:
		return
	day_number += floori(elapsed / CYCLE_LENGTH)
	elapsed = fposmod(elapsed, CYCLE_LENGTH)
	if day_number % FOG_EVERY_DAYS == 0:
		fog_arrived.emit()


func is_night() -> bool:
	return elapsed >= DAY_LENGTH


func _apply() -> void:
	fog_amount = 0.0
	if day_number % FOG_EVERY_DAYS == 0:
		fog_amount = smoothstep(0.0, FOG_EDGE, elapsed) * (
			1.0 - smoothstep(CYCLE_LENGTH - FOG_EDGE, CYCLE_LENGTH, elapsed))
	var since_dusk := elapsed - DAY_LENGTH
	night_amount = 0.0 if since_dusk < 0.0 else (
		smoothstep(0.0, TWILIGHT, since_dusk) *
		(1.0 - smoothstep(NIGHT_LENGTH - TWILIGHT, NIGHT_LENGTH, since_dusk)))
	var twilight := 4.0 * night_amount * (1.0 - night_amount)
	var progress := clampf(elapsed / DAY_LENGTH, 0.0, 1.0)
	var azimuth := lerpf(-1.02, .91, progress)
	var elevation := .31 + sin(progress * PI) * .54
	var daylight := Vector3(sin(azimuth) * cos(elevation), sin(elevation), -cos(azimuth) * cos(elevation))
	var moonlight := Vector3(-.4, .63, .66).normalized()
	var direction := daylight.slerp(moonlight, night_amount)
	sun.basis = Basis.looking_at(-direction, Vector3.UP)
	sun.light_color = Color("#fff1da").lerp(Color("#9bb9de"), night_amount).lerp(Color("#ffd09c"), twilight * .30)
	sun.light_energy = lerpf(.88, .085, night_amount) * lerpf(1.0, .44, fog_amount)

	environment.ambient_light_color = Color("#cad4e1").lerp(Color("#849ac4"), night_amount)
	environment.ambient_light_energy = lerpf(.63, .27, night_amount)
	environment.fog_density = lerpf(.00049 + night_amount * .00022, .043, fog_amount)
	environment.fog_light_color = Color("#9baeb6").lerp(Color("#26374f"), night_amount).lerp(
		Color("#a3b3ad").lerp(Color("#4c6071"), night_amount), fog_amount)
	environment.fog_sky_affect = lerpf(.38, .96, fog_amount)
	environment.fog_height = lerpf(185.0, 112.0, fog_amount)
	environment.fog_height_density = .004 * fog_amount
	sky_material.set_shader_parameter("sun_direction", direction)
	sky_material.set_shader_parameter("night_amount", night_amount)
	sky_material.set_shader_parameter("low_fog", fog_amount)
	RenderingServer.global_shader_parameter_set("city_night", night_amount)
	RenderingServer.global_shader_parameter_set("city_low_fog", fog_amount)
