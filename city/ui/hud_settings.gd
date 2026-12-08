extends RefCounted

const CONFIG_PATH := "user://hud_settings.cfg"
const HUD_MIN := .65
const HUD_MAX := 1.45
const MAP_MIN := .70
const MAP_MAX := 1.75
const TEXT_MIN := .90
const TEXT_MAX := 1.40
const DISTANCE_MIN := 600
const DISTANCE_MAX := 4500
const DISTANCE_STEP := 100
const DEFAULT_RENDER_DISTANCE := 1400

const GRAPHICS := [
	{"label": "Low", "resolution": .68,
		"shadows": false, "shadow_distance": 0.0, "lights": 6, "default_distance": 800, "detail": false},
	{"label": "Balanced", "resolution": .88,
		"shadows": true, "shadow_distance": 165.0, "lights": 12, "default_distance": DEFAULT_RENDER_DISTANCE, "detail": true},
	{"label": "High", "resolution": 1.0,
		"shadows": true, "shadow_distance": 280.0, "lights": 20, "default_distance": 2400, "detail": true},
]

var hud_scale := 1.0
var map_scale := 1.0
var menu_text_scale := 1.0
var graphics_level := 1
var render_distance := DEFAULT_RENDER_DISTANCE
var config_path := CONFIG_PATH


func load_values() -> void:
	graphics_level = 0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1
	var config := ConfigFile.new()
	var loaded := config.load(config_path) == OK
	if loaded:
		graphics_level = clampi(int(config.get_value("graphics", "preset", graphics_level)), 0, GRAPHICS.size() - 1)
		hud_scale = clampf(float(config.get_value("hud", "scale", 1.0)), HUD_MIN, HUD_MAX)
		map_scale = clampf(float(config.get_value("hud", "map_scale", 1.0)), MAP_MIN, MAP_MAX)
		menu_text_scale = clampf(float(config.get_value("hud", "menu_text_scale", 1.0)), TEXT_MIN, TEXT_MAX)
	var fallback: int = GRAPHICS[graphics_level].default_distance
	render_distance = clampi(int(config.get_value("graphics", "render_distance", fallback)), DISTANCE_MIN, DISTANCE_MAX) if loaded else fallback


func save_values() -> void:
	var config := ConfigFile.new()
	config.set_value("hud", "scale", hud_scale)
	config.set_value("hud", "map_scale", map_scale)
	config.set_value("hud", "menu_text_scale", menu_text_scale)
	config.set_value("graphics", "preset", graphics_level)
	config.set_value("graphics", "render_distance", render_distance)
	var error := config.save(config_path)
	if error != OK:
		push_warning("Could not save HUD settings: %s" % error_string(error))
