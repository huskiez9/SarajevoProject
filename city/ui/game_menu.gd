extends Control

signal graphics_changed(level: int)
signal render_distance_changed(meters: int)

const HudSettings := preload("res://city/ui/hud_settings.gd")
const Inventory := preload("res://city/ui/inventory.gd")
const InventoryPanel := preload("res://city/ui/inventory_panel.gd")
const Custody := preload("res://city/civic/custody_cell.gd")
const ContextHud := preload("res://city/ui/context_hud.gd")
const Market := preload("res://city/civic/market.gd")
const NightHouses := preload("res://city/civic/night_houses.gd")
const Minimap := preload("res://city/civic/minimap.gd")
const TramTransition := preload("res://city/ui/tram_transition.gd")
const MenuSebilj := preload("res://city/ui/menu_sebilj.gd")
const MenuArt := preload("res://city/ui/menu_art.gd")
const PAPER := MenuArt.PAPER
const SIGNAL := MenuArt.BRASS
const FRAME := MenuArt.INK
const FARE := 5
const TITLE_FOCUS := Vector3(-173, 79, -102)
const TITLE_ORBIT_RADIUS := 640.0
const TITLE_ORBIT_SPEED := TAU / 105.0

enum Screen { PLAY, TITLE, PAUSE, SETTINGS, MAP, INVENTORY, SHOP, TICKETS, SAVES, CAUGHT, CUSTODY }

var player: CharacterBody3D
var atmosphere: Node
var hud: CanvasLayer
var minimap: Minimap
var hotbar: Control
var title_camera: Camera3D
var title_angle := -.70
var title_lookout: TextureRect
var title_heading: Label
var title_logo: TextureRect
var render_distance_save := Timer.new()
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
var shade: Control
var menu_sebilj: MenuSebilj
var panel_layout: MarginContainer
var panel_scroll: ScrollContainer
var card: PanelContainer
var content: VBoxContainer
var enter_custody: Callable
var release_custody: Callable
var custody_remaining := 0.0
var custody_clock: Label
var custody_status: Label
var captured_at := ""
var travel_sites: Array
var near_ticket_stop: Callable
var make_checkpoint: Callable
var restore_checkpoint: Callable
var saves_return: Screen = Screen.TITLE
var save_status := ""
var travel_to: Callable
var travel_stop: Callable
var transition: TramTransition
var travel_fare: Label
var travel_panel: PanelContainer
var travel_status: Label
var first_ticket: Button
var traveling := false
var wipe: Control
var wipe_progress := 0.0
var wipe_backwards := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	render_distance_save.one_shot = true
	render_distance_save.wait_time = .28
	render_distance_save.timeout.connect(settings.save_values)
	add_child(render_distance_save)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inventory.changed.connect(_update_hotbar)
	houses.caught_by_guard.connect(_caught, CONNECT_DEFERRED)
	attribution = hud.get_node("Attribution")
	var title_environment := atmosphere.environment.duplicate() as Environment
	title_environment.fog_density = .00062
	title_environment.fog_light_color = Color("#7b8889")
	title_environment.fog_sky_affect = .14
	title_environment.adjustment_saturation = .78
	title_camera.environment = title_environment
	_build_frame()
	_build_travel_panel()
	transition = TramTransition.new()
	add_child(transition)
	transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wipe = Control.new()
	wipe.draw.connect(_draw_menu_wipe)
	wipe.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(wipe)
	wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wipe.hide()
	get_viewport().size_changed.connect(_apply_hud_sizes)
	_show_screen(Screen.TITLE if start_in_menu else Screen.PLAY)
	if inventory.detained:
		_caught.call_deferred("")


func _process(delta: float) -> void:
	if screen == Screen.CUSTODY and not traveling and not wipe.visible and custody_remaining > 0.0:
		custody_remaining = maxf(0.0, custody_remaining - delta)
		_update_custody_clock()
		if custody_remaining <= 0.0:
			_request_custody_release()
	if title_camera.current:
		title_angle = fposmod(title_angle + delta * TITLE_ORBIT_SPEED, TAU)
		_pose_title_camera()


func _pose_title_camera() -> void:
	var orbit := Vector3(cos(title_angle), 0.0, sin(title_angle))
	title_camera.position = TITLE_FOCUS + orbit * TITLE_ORBIT_RADIUS + Vector3.UP * 262.0
	var tangent := orbit.cross(Vector3.UP)
	title_camera.look_at(TITLE_FOCUS - tangent * 101.0)
	if title_lookout.visible:
		_place_title_lookout()


func _place_title_lookout() -> void:
	var viewport_size := get_viewport_rect().size
	var portrait_height := viewport_size.y * .80
	var portrait_width := portrait_height * title_lookout.texture.get_width() / title_lookout.texture.get_height()
	var drift := sin(title_angle) * minf(26.0, viewport_size.x * .020)
	title_lookout.size = Vector2(portrait_width, portrait_height)
	title_lookout.position = Vector2(viewport_size.x * .84 - portrait_width * .5 + drift,
		viewport_size.y - portrait_height * .86)



func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if traveling or wipe.visible or houses.transitioning:
		get_viewport().set_input_as_handled()
		return
	var key: Key = event.keycode if event.keycode != 0 else event.physical_keycode
	if screen == Screen.CUSTODY:
		if key == KEY_SPACE or key == KEY_ENTER:
			_request_custody_release()
		get_viewport().set_input_as_handled()
		return
	if key == KEY_M and screen in [Screen.PLAY, Screen.MAP]:
		_navigate(Screen.MAP if screen == Screen.PLAY else Screen.PLAY)
	elif key == KEY_T and screen == Screen.PLAY and near_ticket_stop.call():
		_navigate(Screen.TICKETS)
	elif key == KEY_T and screen == Screen.TICKETS:
		_navigate(Screen.PLAY)
	elif key == KEY_I and screen in [Screen.PLAY, Screen.SHOP, Screen.INVENTORY]:
		_navigate(Screen.PLAY if screen == Screen.INVENTORY else Screen.INVENTORY)
	elif key == KEY_E and screen == Screen.PLAY and market.active >= 0 and not houses.blocks_market():
		shop_stall = market.active
		_navigate(Screen.SHOP)
	elif key == KEY_E and screen == Screen.SHOP:
		_navigate(Screen.PLAY)
	elif key >= KEY_1 and key <= KEY_3 and screen in [Screen.SHOP, Screen.INVENTORY]:
		if screen == Screen.SHOP:
			inventory_panel.buy_product(key - KEY_1)
		else:
			inventory_panel.assign_slot(key - KEY_1)
	elif key == KEY_ESCAPE:
		match screen:
			Screen.PLAY:
				_navigate(Screen.PAUSE)
			Screen.MAP, Screen.PAUSE, Screen.SHOP, Screen.INVENTORY, Screen.TICKETS:
				_navigate(Screen.PLAY)
			Screen.SETTINGS:
				_navigate(settings_return)
			Screen.SAVES:
				_navigate(saves_return)
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()


func _navigate(next: Screen) -> void:
	if wipe.visible or traveling or next == screen:
		return
	if screen == Screen.PLAY:
		get_tree().paused = true
	var backwards := next in [Screen.PLAY, Screen.TITLE, Screen.PAUSE] and screen != Screen.PLAY
	_wipe_to(_show_screen.bind(next), backwards)


func _wipe_to(swap: Callable, backwards: bool) -> void:
	wipe_backwards = backwards
	wipe.show()
	_set_wipe_progress(0.0)
	var motion := wipe.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motion.tween_method(_set_wipe_progress, 0.0, .5, .105).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	motion.tween_callback(swap)
	motion.tween_method(_set_wipe_progress, .5, 1.0, .15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_callback(wipe.hide)


func _set_wipe_progress(progress: float) -> void:
	wipe_progress = progress
	wipe.queue_redraw()


func _draw_menu_wipe() -> void:
	var w := wipe.size.x
	var h := wipe.size.y
	var skew := h*.16
	var span := w+skew+56.0
	var progress := 1.0-wipe_progress if wipe_backwards else wipe_progress
	var left := lerpf(-span-skew-20.0,w+skew+20.0,progress)
	var right := left+span
	wipe.draw_colored_polygon(PackedVector2Array([
		Vector2(left+skew*.5,0), Vector2(right+skew*.5,0),
		Vector2(right-skew*.5,h), Vector2(left-skew*.5,h)
	]), MenuArt.INK)
	var lead := left if wipe_backwards else right
	var trail := -1.0 if wipe_backwards else 1.0
	var upper := Vector2(lead+skew*.5,0)
	var lower := Vector2(lead-skew*.5,h)
	wipe.draw_line(upper, lower, Color(MenuArt.BRASS, .76), maxf(2.0, h * .004), true)
	wipe.draw_line(upper + Vector2(trail * 8.0, 0), lower + Vector2(trail * 8.0, 0),
		Color(MenuArt.ICE_BLUE, .32), 1.0, true)


func _caught(location: String) -> void:
	if screen in [Screen.CAUGHT, Screen.CUSTODY]:
		return
	captured_at = location
	inventory.begin_detention()
	_show_screen(Screen.CAUGHT)
	_wipe_to(_start_custody, false)


func _start_custody() -> void:
	enter_custody.call()
	custody_remaining = atmosphere.CYCLE_LENGTH
	_show_screen(Screen.CUSTODY)


func _request_custody_release() -> void:
	if screen != Screen.CUSTODY or traveling or wipe.visible:
		return
	traveling = true
	_wipe_to(_finish_custody, true)


func _finish_custody() -> void:
	var released: bool = await release_custody.call()
	traveling = false
	if released:
		_show_screen(Screen.PLAY)
		context.show_notice("Released at Policijska stanica Centar · Cash confiscated", 6.0)
	else:
		custody_status.text = "Release could not be saved. Press Space to retry."


func _update_custody_clock() -> void:
	var minutes_left := ceili(custody_remaining * 1440.0 / atmosphere.CYCLE_LENGTH)
	custody_clock.text = "%02d h %02d min remaining" % [floori(minutes_left / 60.0), minutes_left % 60]


func _show_screen(next: Screen) -> void:
	var entering_city := title_camera.current and next == Screen.PLAY
	screen = next
	var title_view := screen == Screen.TITLE or (screen == Screen.SETTINGS and settings_return == Screen.TITLE) 		or (screen == Screen.SAVES and saves_return == Screen.TITLE)
	atmosphere.running = not title_view and screen not in [Screen.CAUGHT, Screen.CUSTODY]
	var expanded := screen == Screen.MAP
	var playing := screen == Screen.PLAY
	houses.enabled = playing
	hotbar.show_held = playing
	hotbar.queue_redraw()
	var in_settings := screen == Screen.SETTINGS
	var showing_items := screen in [Screen.INVENTORY, Screen.SHOP]
	var tickets := screen == Screen.TICKETS
	var showing_menu := screen in [Screen.TITLE, Screen.PAUSE, Screen.SETTINGS, Screen.SAVES, Screen.CAUGHT, Screen.CUSTODY] or showing_items
	get_tree().paused = expanded or tickets or showing_items or screen in [Screen.PAUSE, Screen.SAVES, Screen.CAUGHT] or (in_settings and not title_view)
	player.set_physics_process(not title_view)
	player.set_process_unhandled_input(not title_view)
	if title_view:
		_pose_title_camera()
		title_camera.make_current()
	else:
		player.get_node("Eyes").make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing or screen == Screen.CUSTODY else Input.MOUSE_MODE_VISIBLE
	hud.visible = playing or expanded or in_settings
	context.visible = playing or in_settings
	_update_hotbar()
	attribution.visible = not expanded
	if entering_city:
		context.show_notice("I  Inventory     M  Map     Esc  Pause", 5.0)
	minimap.set_expanded(expanded)
	travel_panel.visible = tickets
	if tickets:
		travel_status.text = ""
		travel_fare.text = "%d KM per ride   ·   %d KM available" % [FARE, inventory.cash]
		first_ticket.grab_focus()
	shade.visible = showing_menu or tickets
	title_lookout.visible = screen == Screen.TITLE and title_lookout.texture != null
	if title_lookout.visible:
		_place_title_lookout()
	var pause := screen == Screen.PAUSE
	menu_sebilj.anchor_left = .04 if pause else (.69 if showing_items or tickets else .60)
	menu_sebilj.anchor_right = .47 if pause else .985
	menu_sebilj.modulate.a = .58 if pause else 1.0
	menu_sebilj.visible = shade.visible and screen not in [Screen.TITLE, Screen.CAUGHT, Screen.CUSTODY]
	shade.queue_redraw()
	card.size_flags_horizontal = Control.SIZE_FILL if showing_items else Control.SIZE_SHRINK_BEGIN
	card.add_theme_stylebox_override("panel", _settings_card() if in_settings or showing_items or screen in [Screen.SAVES, Screen.CUSTODY] else StyleBoxEmpty.new())
	panel_layout.visible = showing_menu
	inventory_panel = null
	if showing_menu:
		panel_scroll.get_v_scroll_bar().value = 0
		_build_screen()
	_apply_hud_sizes()


func _apply_hud_sizes() -> void:
	var hud_scale := settings.hud_scale
	var viewport_size := get_viewport_rect().size
	minimap.set_map_scale(settings.map_scale)
	theme.default_font_size = _text_size(16)
	var inset := Vector2(maxf(18.0,viewport_size.x*.075), maxf(18.0,viewport_size.y*.09))
	travel_panel.offset_left = inset.x
	travel_panel.offset_right = -maxf(inset.x, viewport_size.x*.38)
	travel_panel.offset_top = inset.y
	travel_panel.offset_bottom = -inset.y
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
	panel_layout.add_theme_constant_override("margin_left", roundi(clampf(viewport_size.x * .075, 18, 138)))
	var vertical_inset := roundi(clampf(viewport_size.y * .032, 10, 26))
	panel_layout.add_theme_constant_override("margin_top", vertical_inset)
	panel_layout.add_theme_constant_override("margin_bottom", vertical_inset)
	content.add_theme_constant_override("separation", 8 if viewport_size.y < 520.0 else 11)
	var item_screen := screen in [Screen.INVENTORY, Screen.SHOP]
	var right_inset := 18.0
	if item_screen:
		right_inset = clampf(viewport_size.x * .32, 18, maxf(18, viewport_size.x - 490))
	elif screen == Screen.SETTINGS:
		right_inset = maxf(18.0, viewport_size.x - maxf(550.0, viewport_size.x * .54))
	panel_layout.add_theme_constant_override("margin_right", roundi(right_inset))
	if screen == Screen.TITLE and is_instance_valid(title_heading):
		_size_title_wordmark(viewport_size)


func _size_title_wordmark(viewport_size: Vector2) -> void:
	var logo_size := clampf(viewport_size.y * .14, 60.0, 98.0)
	title_logo.custom_minimum_size = Vector2.ONE * logo_size
	var available := maxf(140.0, viewport_size.x * .51 - panel_layout.get_theme_constant("margin_left") - logo_size - 24.0)
	var width := minf(available, 430.0)
	var font := title_heading.get_theme_font("font")
	var size_points := _text_size(45)
	var widest := 1.0
	for word in title_heading.text.split(" ", false):
		widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_points).x)
	title_heading.add_theme_font_size_override("font_size", maxi(20, floori(size_points * minf(1.0, width / widest))))
	title_heading.custom_minimum_size.x = width


func _update_hotbar() -> void:
	var assigned := inventory.slots[0] != "" or inventory.slots[1] != "" or inventory.slots[2] != ""
	hotbar.visible = screen == Screen.SETTINGS or (screen == Screen.PLAY and assigned)


func _build_travel_panel() -> void:
	travel_panel = PanelContainer.new()
	travel_panel.add_theme_stylebox_override("panel", _settings_card())
	add_child(travel_panel)
	travel_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	travel_panel.add_child(layout)
	var title := Label.new()
	title.text = "Tram Line 3"
	title.add_theme_font_override("font", MenuArt.display_font())
	title.add_theme_font_size_override("font_size", 22)
	layout.add_child(title)
	travel_fare = Label.new()
	travel_fare.add_theme_font_size_override("font_size", _text_size(14))
	layout.add_child(travel_fare)
	var scroll_list := ScrollContainer.new()
	scroll_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_list.follow_focus = true
	scroll_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll_list)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_list.add_child(rows)
	for site: Array in travel_sites:
		var button := Button.new()
		button.text = site[0]
		var stop: String = travel_stop.call(site[1])
		button.tooltip_text = "%s via %s" % [site[0], stop]
		button.mouse_entered.connect(_preview_stop.bind(stop))
		button.focus_entered.connect(_preview_stop.bind(stop))
		button.custom_minimum_size.y = 42.0
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_travel.bind(site))
		rows.add_child(button)
		if first_ticket == null:
			first_ticket = button
	travel_status = Label.new()
	travel_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(travel_status)
	var close := Button.new()
	close.text = "Back to street"
	close.pressed.connect(func() -> void: _navigate(Screen.PLAY))
	layout.add_child(close)
	if first_ticket == null:
		first_ticket = close


func _preview_stop(stop: String) -> void:
	if not traveling:
		travel_status.text = "Alight at " + stop


func _travel(site: Array) -> void:
	if traveling or wipe.visible or screen != Screen.TICKETS:
		return
	if inventory.cash < FARE:
		travel_status.text = "You need %d more KM." % (FARE - inventory.cash)
		return
	traveling = true
	transition.begin(site[0], travel_stop.call(site[1]))
	var minimum_screen_time := get_tree().create_timer(1.45)
	await get_tree().create_timer(.17).timeout
	var result: Dictionary = await travel_to.call(site[1], inventory.pay_fare.bind(FARE))
	if minimum_screen_time.time_left > 0.0:
		await minimum_screen_time.timeout
	if result.has("stop"):
		_show_screen(Screen.PLAY)
		context.show_notice("%s · %s · −%d KM" % [result.stop, site[0], FARE], 4.0)
	else:
		travel_status.text = result.error
	var reveal := transition.create_tween()
	reveal.tween_property(transition, "modulate:a", 0.0, .28)
	await reveal.finished
	transition.hide()
	traveling = false


func _build_frame() -> void:
	shade = Control.new()
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shade.draw.connect(_draw_menu_backdrop)
	shade.resized.connect(shade.queue_redraw)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	title_lookout = TextureRect.new()
	title_lookout.name = "TitleLookout"
	if ResourceLoader.exists("res://city/ui/title_lookout.png"):
		title_lookout.texture = load("res://city/ui/title_lookout.png")
	title_lookout.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title_lookout.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_lookout.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_lookout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lookout.hide()
	add_child(title_lookout)

	menu_sebilj = MenuSebilj.new()
	add_child(menu_sebilj)
	menu_sebilj.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_sebilj.anchor_top = .10
	menu_sebilj.anchor_bottom = .90

	panel_layout = MarginContainer.new()
	panel_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel_layout)
	panel_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_scroll = ScrollContainer.new()
	panel_scroll.name = "MenuScroll"
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.follow_focus = true
	panel_layout.add_child(panel_scroll)
	var alignment := VBoxContainer.new()
	alignment.alignment = BoxContainer.ALIGNMENT_CENTER
	alignment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alignment.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_scroll.add_child(alignment)
	card = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment.add_child(card)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(content)
	theme = _menu_theme()


func _draw_menu_backdrop() -> void:
	var w := shade.size.x
	var h := shade.size.y
	var seam := maxf(w*.48, 420.0)
	if screen == Screen.CUSTODY:
		shade.draw_rect(Rect2(Vector2.ZERO, shade.size), Color(MenuArt.INK, .16))
		return
	if screen == Screen.TITLE:
		var upper := Vector2(maxf(seam + h * .06, w * .54), 0)
		var lower := Vector2(seam - h * .05, h)
		var slate := MenuArt.INK.lerp(MenuArt.PANEL, .34)
		var dark := MenuArt.INK.darkened(.36)
		shade.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([Color(slate, .12), Color(slate, .10), Color(dark, .76), Color(dark, .25)]))
		shade.draw_polygon(PackedVector2Array([Vector2.ZERO, upper, lower, Vector2(0, h)]),
			PackedColorArray([Color(slate, .95), Color(slate, .85), dark, dark]))
		shade.draw_line(upper, lower, Color(MenuArt.BRASS, .62), 1.5, true)
		return
	if screen == Screen.PAUSE:
		var top := Vector2(seam+h*.19,0)
		var bottom := Vector2(seam-h*.11,h)
		shade.draw_colored_polygon(PackedVector2Array([
			Vector2.ZERO, top, bottom, Vector2(0,h)
		]), MenuArt.INK.lerp(MenuArt.PANEL,.33))
		shade.draw_line(top, bottom, Color(MenuArt.BRASS, .62), 1.5, true)
		shade.draw_line(Vector2(w * .07, h * .76), Vector2(w * .44, h * .48),
			Color(MenuArt.ICE_BLUE, .23), 1.0, true)
		return
	MenuArt.draw_dark_panel(shade, shade.size)
	var upper := Vector2(seam + h * .19, 0)
	var lower := Vector2(seam - h * .11, h)
	shade.draw_polygon(PackedVector2Array([upper, Vector2(w, 0), Vector2(w, h), lower]),
		PackedColorArray([Color(MenuArt.PANEL, .70), Color(MenuArt.PANEL, .54),
			Color(MenuArt.PANEL, .32), Color(MenuArt.PANEL, .26)]))
	shade.draw_line(upper, lower, Color(MenuArt.BRASS, .44), 1.25, true)


func _build_screen() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	if screen == Screen.TITLE:
		var masthead := HBoxContainer.new()
		masthead.add_theme_constant_override("separation", 14)
		content.add_child(masthead)
		var logo := TextureRect.new()
		title_logo = logo
		logo.texture = preload("res://city/ui/bandit_emblem.png")
		logo.custom_minimum_size = Vector2(98, 98)
		logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		masthead.add_child(logo)
		var title: String = ProjectSettings.get_setting("application/config/name")
		var wordmark := VBoxContainer.new()
		wordmark.add_theme_constant_override("separation", 2)
		wordmark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		masthead.add_child(wordmark)
		var parts := title.rsplit(" ", false, 1)
		var has_year := parts.size() == 2 and parts[1].length() == 4 and parts[1].is_valid_int()
		title_heading = _heading(parts[0] if has_year else title, 45, wordmark)
		title_heading.autowrap_mode = TextServer.AUTOWRAP_WORD
		if has_year:
			var year := Label.new()
			year.text = parts[1]
			year.add_theme_font_size_override("font_size", _text_size(17))
			year.add_theme_color_override("font_color", MenuArt.BRASS)
			wordmark.add_child(year)
		_button("Explore Sarajevo", func() -> void: _navigate(Screen.PLAY)).grab_focus()
		_button("Load save", _open_saves)
		_button("Settings", func() -> void: _open_settings(Screen.TITLE))
		_button("Quit game", func() -> void: get_tree().quit())
	elif screen == Screen.CAUGHT:
		_heading("Detained", 52)
		if not captured_at.is_empty():
			var caught_label := Label.new()
			caught_label.text = "Caught near " + captured_at
			content.add_child(caught_label)
	elif screen == Screen.CUSTODY:
		_heading("One day in custody", 35)
		var station := Label.new()
		station.text = Custody.STATION + " · " + Custody.ADDRESS
		content.add_child(station)
		custody_clock = Label.new()
		custody_clock.add_theme_color_override("font_color", MenuArt.BRASS)
		content.add_child(custody_clock)
		_update_custody_clock()
		_button("Space  ·  Serve sentence now", _request_custody_release).grab_focus()
		custody_status = Label.new()
		custody_status.text = "Cash confiscated on release"
		content.add_child(custody_status)
	elif screen == Screen.PAUSE:
		_heading("Paused", 55)
		_button("Resume", func() -> void: _navigate(Screen.PLAY)).grab_focus()
		_button("Save or load", _open_saves)
		_button("Settings", func() -> void: _open_settings(Screen.PAUSE))
		if start_in_menu:
			_button("Main menu", _return_to_title)
		var keys := Label.new()
		keys.text = "WASD Walk   Shift Run   C Toggle Sneak   Space Jump / Swim\n/ Flight   Q / E Down / Up\nI Inventory   M Map   Y Day courier   G Toss pebble\nR Cut nearby street lamp\n1–3 Tools   Click Use"
		keys.add_theme_font_size_override("font_size", 11)
		content.add_child(keys)
	elif screen == Screen.SAVES:
		_build_save_list()
	elif screen == Screen.SETTINGS:
		_heading("Display settings", 44)
		var first_setting := _slider("HUD size", settings.hud_scale, HudSettings.HUD_MIN, HudSettings.HUD_MAX, _set_hud_scale)
		_slider("Minimap size", settings.map_scale, HudSettings.MAP_MIN, HudSettings.MAP_MAX, _set_map_scale)
		_slider("Menu text size", settings.menu_text_scale, HudSettings.TEXT_MIN, HudSettings.TEXT_MAX, _set_menu_text_scale)
		_graphics_options()
		_slider("Render distance", settings.render_distance, HudSettings.DISTANCE_MIN, HudSettings.DISTANCE_MAX,
			_set_render_distance, HudSettings.DISTANCE_STEP, "m")
		_button("Reset sizes", _reset_sizes)
		_button("Back", func() -> void: _navigate(settings_return))
		first_setting.grab_focus()

	else:
		var shopping := screen == Screen.SHOP
		_heading(market.stall_title(shop_stall) if shopping else "Inventory", 34)
		inventory_panel = InventoryPanel.new()
		content.add_child(inventory_panel)
		var slot_size := clampf(get_viewport_rect().size.x * .064, 57.0, 82.0)
		var list_height := minf(slot_size * 3.0 + 8.0,
			clampf(get_viewport_rect().size.y * .34, 124.0, 252.0))
		inventory_panel.setup(inventory, market.stall_goods(shop_stall) if shopping else [],
			shop_stall if shopping else -1, slot_size, list_height, atmosphere.day_number if atmosphere.is_night() else 0)
		_button("Back", func() -> void: _navigate(Screen.PLAY)).grab_focus()


func _open_saves() -> void:
	saves_return = screen
	save_status = ""
	_navigate(Screen.SAVES)


func _build_save_list() -> void:
	_heading("Saved games", 39)
	if saves_return == Screen.PAUSE:
		_button("Add save", _add_save).grab_focus()
	var entries := inventory.list_saves()
	var first_save: Button
	if not entries.is_empty():
		var scroll := ScrollContainer.new()
		scroll.follow_focus = true
		scroll.custom_minimum_size = Vector2(325, minf(entries.size() * 49.0,
			get_viewport_rect().size.y * .39))
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		content.add_child(scroll)
		var rows := VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(rows)
		for entry in entries:
			var button := Button.new()
			button.text = "Load save %d   ·   %s" % [entry.id, entry.time]
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.pressed.connect(_load_save.bind(entry.id))
			rows.add_child(button)
			if first_save == null:
				first_save = button
	elif save_status.is_empty():
		save_status = "No saved games yet."
	var note := Label.new()
	note.name = "SaveStatus"
	note.text = save_status
	content.add_child(note)
	var back := _button("Back", func() -> void: _navigate(saves_return))
	if saves_return == Screen.TITLE:
		(first_save if is_instance_valid(first_save) else back).grab_focus()


func _add_save() -> void:
	if traveling or wipe.visible or saves_return != Screen.PAUSE:
		return
	save_status = "Saved your progress." if inventory.add_save(make_checkpoint.call()) else "Could not save your progress."
	_show_screen(Screen.SAVES)


func _load_save(id: int) -> void:
	if traveling or wipe.visible:
		return
	var config := inventory.read_save(id)
	if config == null:
		content.get_node("SaveStatus").text = "Could not read this save."
		return
	traveling = true
	var restored: bool = await restore_checkpoint.call(config, inventory.restore_save)
	traveling = false
	if restored:
		_show_screen(Screen.PLAY)
		context.show_notice("Loaded save %d" % id, 3.0)
	else:
		content.get_node("SaveStatus").text = "Could not restore this save."


func _open_settings(previous: Screen) -> void:
	settings_return = previous
	_navigate(Screen.SETTINGS)


func _return_to_title() -> void:
	if wipe.visible or traveling:
		return
	_wipe_to(_reload_title, true)


func _reload_title() -> void:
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


func _set_menu_text_scale(value: float) -> void:
	settings.menu_text_scale = value
	settings.save_values()
	_apply_hud_sizes()


func _text_size(base_size: int) -> int:
	var screen_height := get_viewport_rect().size.y
	var screen_scale := clampf(screen_height / 560.0, .78, 1.0) * clampf(screen_height / 800.0, 1.0, 1.25)
	return roundi(base_size * settings.menu_text_scale * screen_scale)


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
	explanation.modulate = PAPER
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


func _set_render_distance(value: float) -> void:
	settings.render_distance = roundi(value)
	render_distance_save.start()
	render_distance_changed.emit(settings.render_distance)


func _reset_sizes() -> void:
	settings.hud_scale = 1.0
	settings.map_scale = 1.0
	settings.menu_text_scale = 1.0
	settings.save_values()
	_show_screen(Screen.SETTINGS)


func _heading(title: String, font_size: int, parent: Container = null) -> Label:
	var heading := Label.new()
	var display := MenuArt.display_font()
	heading.text = title
	if screen == Screen.TITLE:
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_override("font", display)
	heading.add_theme_font_size_override("font_size", _text_size(font_size))
	heading.add_theme_color_override("font_color", PAPER)
	heading.add_theme_constant_override("outline_size", 4)
	heading.add_theme_color_override("font_outline_color", FRAME)
	(parent if parent != null else content).add_child(heading)
	return heading


func _button(label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(272, 43)
	if screen in [Screen.TITLE, Screen.PAUSE]:
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	content.add_child(button)
	return button


func _slider(label: String, value: float, minimum: float, maximum: float, apply: Callable,
		step := .05, units := "%") -> HSlider:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	content.add_child(group)
	var row := HBoxContainer.new()
	group.add_child(row)
	var title := Label.new()
	title.text = label
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var amount := Label.new()
	amount.text = _slider_value(value, units)
	row.add_child(amount)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(265, 25)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = value
	slider.value_changed.connect(func(new_value: float) -> void:
		amount.text = _slider_value(new_value, units)
		apply.call(new_value))
	group.add_child(slider)
	return slider


func _slider_value(value: float, units: String) -> String:
	return "%d%%" % roundi(value * 100.0) if units == "%" else "%d %s" % [roundi(value), units]


func _settings_card() -> StyleBoxFlat:
	var style := _button_style(MenuArt.PANEL.darkened(.18), MenuArt.EDGE)
	style.set_border_width_all(0)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 18
	style.content_margin_bottom = 20
	return style


func _menu_theme() -> Theme:
	var result := Theme.new()
	result.default_font = MenuArt.interface_font()
	result.default_font_size = 15
	result.set_color("font_color", "Label", PAPER)
	result.set_color("font_color", "Button", PAPER)
	result.set_color("font_hover_color", "Button", FRAME)
	result.set_color("font_pressed_color", "Button", FRAME)
	result.set_color("font_focus_color", "Button", PAPER)
	result.set_stylebox("normal", "Button", _button_style(MenuArt.PANEL.darkened(.12), Color(MenuArt.EDGE, .66)))
	result.set_stylebox("hover", "Button", _button_style(PAPER, SIGNAL))
	result.set_stylebox("pressed", "Button", _button_style(SIGNAL, PAPER))
	var focus := _button_style(Color.TRANSPARENT, MenuArt.BRASS)
	focus.draw_center = false
	focus.border_width_left = 3
	result.set_stylebox("focus", "Button", focus)
	result.set_stylebox("panel", "PopupMenu", _settings_card())
	result.set_color("font_color", "PopupMenu", PAPER)
	result.set_color("font_hover_color", "PopupMenu", FRAME)
	result.set_stylebox("hover", "PopupMenu", _button_style(PAPER, SIGNAL))
	result.set_stylebox("slider", "HSlider", _button_style(MenuArt.INK, MenuArt.EDGE))
	result.set_stylebox("grabber_area", "HSlider", _button_style(MenuArt.EDGE, MenuArt.ICE_BLUE))
	result.set_stylebox("grabber_area_highlight", "HSlider", _button_style(MenuArt.EDGE, PAPER))
	return result


func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.border_width_bottom = 1
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style
