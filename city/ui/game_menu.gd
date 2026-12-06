extends Control

signal graphics_changed(level: int)

const HudSettings := preload("res://city/ui/hud_settings.gd")
const Inventory := preload("res://city/ui/inventory.gd")
const InventoryPanel := preload("res://city/ui/inventory_panel.gd")
const ContextHud := preload("res://city/ui/context_hud.gd")
const Market := preload("res://city/civic/market.gd")
const NightHouses := preload("res://city/civic/night_houses.gd")
const Minimap := preload("res://city/civic/minimap.gd")
const FONT := preload("res://city/civic/street_font.tres")
const PAPER := Color("#f2e4cb")
const GOLD := Color("#c7a878")
const FRAME := Color("#312821")

enum Screen { PLAY, TITLE, PAUSE, SETTINGS, MAP, INVENTORY, SHOP }

var player: CharacterBody3D
var atmosphere: Node
var hud: CanvasLayer
var minimap: Minimap
var hotbar: Control
var title_camera: Camera3D
var start_in_menu := false

var screen: Screen = Screen.PLAY
var settings_return: Screen = Screen.TITLE
var settings: HudSettings
var inventory: Inventory
var market: Market
var houses: NightHouses
var context: ContextHud
var inventory_panel: InventoryPanel
var shop_stall := -1
var attribution: Label
var shade: TextureRect
var panel_layout: MarginContainer
var card: PanelContainer
var content: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inventory.changed.connect(_update_hotbar)
	attribution = hud.get_node("Attribution")
	_build_frame()
	get_viewport().size_changed.connect(_apply_hud_sizes)
	_show_screen(Screen.TITLE if start_in_menu else Screen.PLAY)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if key == KEY_M and screen in [Screen.PLAY, Screen.MAP]:
		_show_screen(Screen.MAP if screen == Screen.PLAY else Screen.PLAY)
	elif key == KEY_I and screen in [Screen.PLAY, Screen.SHOP, Screen.INVENTORY]:
		_show_screen(Screen.PLAY if screen == Screen.INVENTORY else Screen.INVENTORY)
	elif key == KEY_E and screen == Screen.PLAY and market.active >= 0 and not houses.blocks_market():
		shop_stall = market.active
		_show_screen(Screen.SHOP)
	elif key == KEY_E and screen == Screen.SHOP:
		_show_screen(Screen.PLAY)
	elif key >= KEY_1 and key <= KEY_3 and screen in [Screen.SHOP, Screen.INVENTORY]:
		if screen == Screen.SHOP:
			inventory_panel.buy_product(key - KEY_1)
		else:
			inventory_panel.assign_slot(key - KEY_1)
	elif key == KEY_ESCAPE:
		match screen:
			Screen.PLAY:
				_show_screen(Screen.PAUSE)
			Screen.MAP, Screen.PAUSE, Screen.SHOP, Screen.INVENTORY:
				_show_screen(Screen.PLAY)
			Screen.SETTINGS:
				_show_screen(settings_return)
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()


func _show_screen(next: Screen) -> void:
	var entering_city := screen == Screen.TITLE and next == Screen.PLAY
	screen = next
	var title_view := screen == Screen.TITLE or (screen == Screen.SETTINGS and settings_return == Screen.TITLE)
	atmosphere.running = not title_view
	var expanded := screen == Screen.MAP
	var playing := screen == Screen.PLAY
	houses.enabled = playing
	hotbar.show_held = playing
	hotbar.queue_redraw()
	var in_settings := screen == Screen.SETTINGS
	var showing_items := screen in [Screen.INVENTORY, Screen.SHOP]
	var showing_menu := screen in [Screen.TITLE, Screen.PAUSE, Screen.SETTINGS] or showing_items
	get_tree().paused = expanded or showing_items or screen == Screen.PAUSE or (in_settings and not title_view)
	player.set_physics_process(not title_view)
	player.set_process_unhandled_input(not title_view)
	if title_view:
		title_camera.make_current()
	else:
		player.get_node("Eyes").make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing else Input.MOUSE_MODE_VISIBLE
	hud.visible = playing or expanded or in_settings
	context.visible = playing or in_settings
	_update_hotbar()
	attribution.visible = not expanded
	if entering_city:
		context.show_notice("I  Inventory     M  Map     Esc  Pause", 5.0)
	minimap.set_expanded(expanded)
	shade.visible = showing_menu
	shade.modulate.a = .32 if in_settings else (0.65 if showing_items else 1.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if showing_items else Control.SIZE_SHRINK_BEGIN
	card.add_theme_stylebox_override("panel", _settings_card() if in_settings or showing_items else StyleBoxEmpty.new())
	panel_layout.visible = showing_menu
	inventory_panel = null
	if showing_menu:
		_build_screen()
	_apply_hud_sizes()


func _apply_hud_sizes() -> void:
	var hud_scale := settings.hud_scale
	var viewport_size := get_viewport_rect().size
	minimap.set_map_scale(settings.map_scale)
	context.set_layout(hud_scale, screen == Screen.SETTINGS)
	var credit_font := attribution.get_theme_font("font")
	var credit_width := credit_font.get_string_size(attribution.text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, attribution.get_theme_font_size("font_size")).x
	var credit_scale := minf(hud_scale, maxf(1.0, viewport_size.x - 40.0 * hud_scale) / maxf(1.0, credit_width))
	attribution.scale = Vector2.ONE * credit_scale
	attribution.pivot_offset = Vector2(0, attribution.size.y)
	attribution.offset_left = 20.0 * hud_scale
	attribution.offset_top = -24.0 - 10.0 * hud_scale
	attribution.offset_bottom = -10.0 * hud_scale
	hotbar.scale = Vector2.ONE * hud_scale
	hotbar.pivot_offset = Vector2(74, 45)
	hotbar.offset_top = -45.0 - 35.0 * hud_scale
	hotbar.offset_bottom = -35.0 * hud_scale
	var centered := screen in [Screen.SHOP, Screen.INVENTORY]
	panel_layout.add_theme_constant_override("margin_left",
		18 if centered else roundi(clampf(viewport_size.x * .085, 18, 138)))
	panel_layout.add_theme_constant_override("margin_right", 18)


func _update_hotbar() -> void:
	var assigned := inventory.slots[0] != "" or inventory.slots[1] != "" or inventory.slots[2] != ""
	hotbar.visible = screen == Screen.SETTINGS or (screen == Screen.PLAY and assigned)


func _build_frame() -> void:
	shade = TextureRect.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .49, 1.0])
	gradient.colors = PackedColorArray([Color("#171313"), Color("#251c198a"), Color("#32252520")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, .5)
	texture.fill_to = Vector2(1, .5)
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	panel_layout = MarginContainer.new()
	panel_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel_layout)
	panel_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var alignment := VBoxContainer.new()
	alignment.alignment = BoxContainer.ALIGNMENT_CENTER
	alignment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_layout.add_child(alignment)
	card = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment.add_child(card)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(content)
	theme = _menu_theme()


func _build_screen() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	if screen == Screen.TITLE:
		_heading("Sarajevo", 70)
		_button("Explore Sarajevo", func() -> void: _show_screen(Screen.PLAY)).grab_focus()
		_button("Settings", func() -> void: _open_settings(Screen.TITLE))
		_button("Quit game", func() -> void: get_tree().quit())
	elif screen == Screen.PAUSE:
		_heading("Paused", 55)
		_button("Resume", func() -> void: _show_screen(Screen.PLAY)).grab_focus()
		_button("Settings", func() -> void: _open_settings(Screen.PAUSE))
		if start_in_menu:
			_button("Main menu", _return_to_title)
		var keys := Label.new()
		keys.text = "WASD Walk   Shift Run   Space Jump / Swim\n/ Flight   Q / E Down / Up\nI Inventory   M Map\n1–3 Tools   Click Use"
		keys.add_theme_font_size_override("font_size", 11)
		content.add_child(keys)
	elif screen == Screen.SETTINGS:
		_heading("Display settings", 44)
		_slider("HUD size", settings.hud_scale, HudSettings.HUD_MIN, HudSettings.HUD_MAX, _set_hud_scale)
		_slider("Minimap size", settings.map_scale, HudSettings.MAP_MIN, HudSettings.MAP_MAX, _set_map_scale)
		_graphics_options()
		_button("Reset sizes", _reset_sizes)
		_button("Back", func() -> void: _show_screen(settings_return)).grab_focus()

	else:
		var shopping := screen == Screen.SHOP
		_heading(market.stall_title(shop_stall) if shopping else "Inventory", 34)
		inventory_panel = InventoryPanel.new()
		content.add_child(inventory_panel)
		inventory_panel.setup(inventory, market.stall_goods(shop_stall) if shopping else [])
		_button("Back", func() -> void: _show_screen(Screen.PLAY)).grab_focus()


func _open_settings(previous: Screen) -> void:
	settings_return = previous
	_show_screen(Screen.SETTINGS)


func _return_to_title() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _set_hud_scale(value: float) -> void:
	settings.hud_scale = value
	settings.save_values()
	_apply_hud_sizes()


func _set_map_scale(value: float) -> void:
	settings.map_scale = value
	settings.save_values()
	_apply_hud_sizes()


func _graphics_options() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	content.add_child(row)
	var label := Label.new()
	label.text = "Graphics"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var options := OptionButton.new()
	options.name = "GraphicsPreset"
	for entry: Dictionary in HudSettings.GRAPHICS:
		options.add_item(entry.label)
	options.select(settings.graphics_level)
	row.add_child(options)
	var explanation := Label.new()
	explanation.add_theme_font_size_override("font_size", 11)
	explanation.modulate = Color("#d9c29e")
	content.add_child(explanation)
	_describe_graphics(explanation, settings.graphics_level)
	options.item_selected.connect(func(level: int) -> void:
		settings.graphics_level = level
		settings.save_values()
		_describe_graphics(explanation, level)
		graphics_changed.emit(level))


func _describe_graphics(label: Label, level: int) -> void:
	var style: Array[String] = ["Chunky pixels", "Retro pixels", "Light pixel filter"]
	label.text = "%d%% 3D resolution · %s" % [
		roundi(float(HudSettings.GRAPHICS[level].resolution) * 100.0), style[level]]


func _reset_sizes() -> void:
	settings.hud_scale = 1.0
	settings.map_scale = 1.0
	settings.save_values()
	_show_screen(Screen.SETTINGS)


func _heading(title: String, font_size: int) -> void:
	var heading := Label.new()
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Times New Roman"])
	heading.text = title
	heading.add_theme_font_override("font", serif)
	heading.add_theme_font_size_override("font_size", font_size)
	heading.add_theme_color_override("font_color", PAPER)
	heading.add_theme_constant_override("outline_size", 4)
	heading.add_theme_color_override("font_outline_color", Color("#1c1510"))
	content.add_child(heading)


func _button(label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(270, 43)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	content.add_child(button)
	return button


func _slider(label: String, value: float, minimum: float, maximum: float, apply: Callable) -> void:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	content.add_child(group)
	var row := HBoxContainer.new()
	group.add_child(row)
	var title := Label.new()
	title.text = label
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var percentage := Label.new()
	percentage.text = "%d%%" % roundi(value * 100.0)
	row.add_child(percentage)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(265, 25)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = .05
	slider.value = value
	slider.value_changed.connect(func(new_value: float) -> void:
		percentage.text = "%d%%" % roundi(new_value * 100.0)
		apply.call(new_value))
	group.add_child(slider)


func _settings_card() -> StyleBoxFlat:
	var style := _button_style(Color("#241c19f5"), Color("#8e7558"))
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 20
	return style


func _menu_theme() -> Theme:
	var result := Theme.new()
	result.default_font = FONT
	result.default_font_size = 15
	result.set_color("font_color", "Label", PAPER)
	result.set_color("font_color", "Button", PAPER)
	result.set_color("font_hover_color", "Button", PAPER)
	result.set_color("font_focus_color", "Button", PAPER)
	result.set_stylebox("normal", "Button", _button_style(Color(FRAME, .94), Color("#716051")))
	result.set_stylebox("hover", "Button", _button_style(Color("#54402e"), GOLD))
	result.set_stylebox("pressed", "Button", _button_style(Color("#634c34"), GOLD))
	var focus := _button_style(Color.TRANSPARENT, GOLD)
	focus.draw_center = false
	result.set_stylebox("focus", "Button", focus)
	return result


func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style
