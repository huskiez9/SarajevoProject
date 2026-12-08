extends RefCounted

const CONFIG_PATH := "user://hud_settings.cfg"
const HUD_MIN := .65
const HUD_MAX := 1.45
const MAP_MIN := .70
const MAP_MAX := 1.75
const TEXT_MIN := .90
const TEXT_MAX := 1.40

const GRAPHICS := [
	{"label": "Low", "resolution": .68,
		"shadows": false, "shadow_distance": 0.0, "lights": 6, "far": 2800.0, "detail": false},
	{"label": "Balanced", "resolution": .88,
		"shadows": true, "shadow_distance": 165.0, "lights": 12, "far": 3750.0, "detail": true},
	{"label": "High", "resolution": 1.0,
		"shadows": true, "shadow_distance": 280.0, "lights": 20, "far": 4500.0, "detail": true},
]

var hud_scale := 1.0
var map_scale := 1.0
var menu_text_scale := 1.0
var graphics_level := 1


func load_values() -> void:
	graphics_level = 0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		graphics_level = clampi(int(config.get_value("graphics", "preset", graphics_level)), 0, GRAPHICS.size() - 1)
		hud_scale = clampf(float(config.get_value("hud", "scale", 1.0)), HUD_MIN, HUD_MAX)
		map_scale = clampf(float(config.get_value("hud", "map_scale", 1.0)), MAP_MIN, MAP_MAX)
		menu_text_scale = clampf(float(config.get_value("hud", "menu_text_scale", 1.0)), TEXT_MIN, TEXT_MAX)


func save_values() -> void:
	var config := ConfigFile.new()
	config.set_value("hud", "scale", hud_scale)
	config.set_value("hud", "map_scale", map_scale)
	config.set_value("hud", "menu_text_scale", menu_text_scale)
	config.set_value("graphics", "preset", graphics_level)
	var error := config.save(CONFIG_PATH)
	if error != OK:
		push_warning("Could not save HUD settings: %s" % error_string(error))
