extends VBoxContainer

const Tools := preload("res://city/ui/tool_sprites.gd")
const MenuArt := preload("res://city/ui/menu_art.gd")
const Inventory := preload("res://city/ui/inventory.gd")
const Sprites := preload("res://city/ui/item_sprites.gd")
const ItemSlot := preload("res://city/ui/item_slot.gd")
const GRID_COLUMNS := 6
const GRID_GAP := 4.0
const MINIMUM_CELLS := 18

var inventory: Inventory
var products: Array
var stall_id := -1
var night_number := 0
var cell_size := 46.0
var preferred_cell_size := 46.0
var grid_columns := GRID_COLUMNS
var selected_item := ""
var wallet: Label
var shop_rows: VBoxContainer
var scroll := ScrollContainer.new()
var grid: GridContainer
var quickbar: HBoxContainer
var selection: Label
var feedback := Label.new()


func setup(model: Inventory, stock: Array = [], stall := -1,
		slot_size := 46.0, list_height := 146.0, night := 0) -> void:
	inventory = model
	products = stock
	stall_id = stall
	night_number = night
	cell_size = slot_size
	preferred_cell_size = slot_size
	add_theme_constant_override("separation", 8)
	wallet = Label.new()
	add_child(wallet)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	if products.is_empty():
		_section("Backpack")
		grid = GridContainer.new()
		quickbar = HBoxContainer.new()
		selection = Label.new()
		scroll.custom_minimum_size.y = list_height
		grid.columns = grid_columns
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		scroll.add_child(grid)
		add_child(scroll)
		_section("Quickbar")
		quickbar.add_theme_constant_override("separation", 4)
		add_child(quickbar)
		_add_core_tools()
		selection.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(selection)
		var help := Label.new()
		help.text = "Drag to a quick slot or select an item and press 1–3"
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.add_theme_font_size_override("font_size", 12)
		help.modulate = MenuArt.PAPER
		add_child(help)
	else:
		shop_rows = VBoxContainer.new()
		scroll.custom_minimum_size.y = clampf(46.0 * products.size(), list_height * .75, list_height)
		shop_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shop_rows.add_theme_constant_override("separation", 5)
		scroll.add_child(shop_rows)
		add_child(scroll)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size", 12)
	feedback.add_theme_color_override("font_color", MenuArt.BRASS)
	add_child(feedback)
	_refresh()


func _add_core_tools() -> void:
	_section("Permanent tools")
	var row := HBoxContainer.new()
	add_child(row)
	var hint := Label.new()
	hint.custom_minimum_size.y = 15.0
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#b9b9bbd0"))
	for index in Tools.START_TOOLS.size():
		var button := Button.new()
		button.icon = Tools.texture_for(Tools.START_TOOLS[index])
		button.text = str(index + 4)
		button.custom_minimum_size = Vector2(40, 25)
		button.add_theme_constant_override("icon_max_width", 18)
		button.add_theme_stylebox_override("normal", MenuArt.frame(Color("#2d2d30"), Color("#626267")))
		button.add_theme_stylebox_override("hover", MenuArt.frame(Color("#39393d"), Color("#7d7d82")))
		button.modulate = Color("#b4b4b7")
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_entered.connect(func() -> void: hint.text = Tools.TOOL_HINTS[index])
		button.mouse_exited.connect(func() -> void: hint.text = "")
		row.add_child(button)
	add_child(hint)


func set_available_width(width: float) -> void:
	if not is_instance_valid(grid):
		return
	var columns := clampi(floori((width + GRID_GAP) / (46.0 + GRID_GAP)), 3, GRID_COLUMNS)
	var next_size := clampf(floorf((width - GRID_GAP * (columns - 1)) / columns), 33.0, preferred_cell_size)
	if columns != grid_columns:
		grid_columns = columns
		grid.columns = columns
		cell_size = next_size
		_refresh()
	elif next_size != cell_size:
		cell_size = next_size
		for row: Container in [grid, quickbar]:
			for cell: ItemSlot in row.get_children():
				cell.custom_minimum_size = Vector2.ONE * cell_size


func focus_primary() -> bool:
	var entries: Array[Node] = grid.get_children() if is_instance_valid(grid) else shop_rows.get_children()
	for entry: Control in entries:
		var button := (entry if is_instance_valid(grid) else entry.get_child(1)) as Button
		if is_instance_valid(button) and button.focus_mode != Control.FOCUS_NONE and not button.disabled:
			button.grab_focus()
			return true
	return false


func buy_product(index: int) -> void:
	if index < 0 or index >= products.size():
		return
	var item: String = products[index][0]
	var price: int = products[index][1]
	match inventory.buy(item, price):
		Inventory.Purchase.BOUGHT:
			feedback.text = "Stored %s in your backpack." % item
		Inventory.Purchase.TOO_EXPENSIVE:
			feedback.text = "You need %d more KM." % (price - inventory.cash)
		Inventory.Purchase.SAVE_FAILED:
			feedback.text = "Couldn't save the purchase. Your balance is unchanged."
	wallet.text = "%d KM" % inventory.cash


func _theft_id(item: String) -> String:
	return "stall:%d:%s" % [stall_id, item]


func _steal_product(item: String, button: Button) -> void:
	if inventory.collect(_theft_id(item), item, night_number):
		button.disabled = true
		button.text = "Taken"
		feedback.text = "Stole %s." % item
	else:
		feedback.text = "Could not take %s." % item


func assign_slot(index: int) -> void:
	if index < 0 or index >= Inventory.SLOT_COUNT:
		return
	if selected_item.is_empty():
		_select(inventory.slots[index])
		return
	_assign(selected_item, index)


func _assign(item: String, index: int) -> void:
	if not inventory.assign(item, index):
		feedback.text = "Couldn't save the quick slot."
	elif inventory.slots[index] == item:
		feedback.text = "%s assigned to slot %d." % [item, index + 1]
	else:
		feedback.text = "Cleared slot %d." % (index + 1)
	_refresh()


func _drop_item(item: String, from_slot: int, to_slot: int) -> void:
	if to_slot < 0:
		if from_slot >= 0 and inventory.slots[from_slot] == item:
			_assign(item, from_slot)
	elif to_slot != from_slot and inventory.slots[to_slot] != item:
		selected_item = item
		_assign(item, to_slot)


func _refresh() -> void:
	wallet.text = "%d KM" % inventory.cash
	if not products.is_empty():
		_clear(shop_rows)
		for i in products.size():
			_shop_row(i)
		return
	var scroll_position := scroll.scroll_vertical
	var focused := get_viewport().gui_get_focus_owner() as ItemSlot
	var focused_item := focused.item if is_instance_valid(focused) else ""
	var focused_slot := focused.quick_index if is_instance_valid(focused) else -1
	_clear(grid)
	_clear(quickbar)
	var names: Array = inventory.items.keys()
	for tool: String in Tools.START_TOOLS:
		names.erase(tool)
	names.sort()
	if not names.has(selected_item):
		selected_item = str(names[0]) if not names.is_empty() else ""
	var count := ceili(float(maxi(MINIMUM_CELLS, names.size())) / grid_columns) * grid_columns
	var next_focus: ItemSlot
	for index in count:
		var item := str(names[index]) if index < names.size() else ""
		var cell := _slot(grid, item)
		if not item.is_empty():
			cell.pressed.connect(_select.bind(item))
			if focused_slot < 0 and focused_item == item:
				next_focus = cell
	for index in Inventory.SLOT_COUNT:
		var cell := _slot(quickbar, inventory.slots[index], index)
		cell.pressed.connect(assign_slot.bind(index))
		if focused_slot == index:
			next_focus = cell
	_select(selected_item)
	if is_instance_valid(next_focus):
		next_focus.grab_focus()
	scroll.set_deferred("scroll_vertical", scroll_position)


func _slot(parent: Container, item: String, quick_index := -1) -> ItemSlot:
	var cell := ItemSlot.new()
	cell.cell_size = cell_size
	cell.item = item
	cell.count = inventory.items.get(item, 0)
	if inventory.stolen.has(item):
		cell.resale_value = inventory.resale_price(item)
	cell.quick_index = quick_index
	cell.item_dropped.connect(_drop_item)
	parent.add_child(cell)
	return cell


func _select(item: String) -> void:
	selected_item = item
	selection.text = item if not item.is_empty() else "Backpack is empty"
	if inventory.stolen.has(item):
		var stolen_count: int = inventory.stolen[item]
		var price := inventory.resale_price(item)
		selection.text += "  ·  %d stolen × %d KM" % [stolen_count, price]
	for cell: ItemSlot in grid.get_children():
		cell.highlighted = not item.is_empty() and cell.item == item
		cell.queue_redraw()


func _shop_row(index: int) -> void:
	var product: Array = products[index]
	var entry := HBoxContainer.new()
	shop_rows.add_child(entry)
	var icon := TextureRect.new()
	icon.texture = Sprites.texture_for(product[0])
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * maxf(31.0,cell_size*.63)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.add_child(icon)
	var button := Button.new()
	button.text = "%d   %s" % [index + 1, product[0]]
	var can_steal: bool = stall_id >= 0 and product.size() > 2 and product[2]
	if can_steal:
		button.text = "%d  Buy %s" % [index + 1, product[0]]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = product[0]
	button.pressed.connect(buy_product.bind(index))
	entry.add_child(button)
	var price := Label.new()
	price.text = "%d KM" % product[1]
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.custom_minimum_size.x = get_theme_default_font().get_string_size("0000 KM", HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_default_font_size()).x
	price.add_theme_color_override("font_color", MenuArt.STAMP_INK)
	entry.add_child(price)
	if can_steal:
		var steal := Button.new()
		steal.disabled = inventory.claimed.has(_theft_id(product[0]))
		steal.text = "Taken" if steal.disabled else "Steal"
		steal.pressed.connect(_steal_product.bind(product[0], steal))
		entry.add_child(steal)


func _section(title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var label := Label.new()
	label.text = title.to_upper()
	label.add_theme_font_size_override("font_size", 12)
	label.modulate = MenuArt.BRASS
	row.add_child(label)
	var rule := ColorRect.new()
	rule.color = Color(MenuArt.BRASS, .38)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.custom_minimum_size.y = 1
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(rule)


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
