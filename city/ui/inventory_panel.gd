extends VBoxContainer

const MenuArt := preload("res://city/ui/menu_art.gd")
const Inventory := preload("res://city/ui/inventory.gd")
const Sprites := preload("res://city/ui/item_sprites.gd")
const ItemSlot := preload("res://city/ui/item_slot.gd")
const GRID_COLUMNS := 6
const MINIMUM_CELLS := 18

var inventory: Inventory
var products: Array
var stall_id := -1
var night_number := 0
var cell_size := 46.0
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
	custom_minimum_size.x = 315.0
	add_theme_constant_override("separation", 8)
	wallet = Label.new()
	add_child(wallet)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	if products.is_empty():
		_section("Backpack")
		grid = GridContainer.new()
		quickbar = HBoxContainer.new()
		selection = Label.new()
		scroll.custom_minimum_size.y = list_height
		grid.columns = GRID_COLUMNS
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		scroll.add_child(grid)
		add_child(scroll)
		_section("Quickbar")
		quickbar.add_theme_constant_override("separation", 4)
		add_child(quickbar)
		selection.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(selection)
		var help := Label.new()
		help.text = "Drag items to slots, or select and press 1–3"
		help.add_theme_font_size_override("font_size", 12)
		help.modulate = MenuArt.PAPER
		add_child(help)
	else:
		shop_rows = VBoxContainer.new()
		scroll.custom_minimum_size.y = maxf(46.0 * products.size(), list_height * .75)
		shop_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shop_rows.add_theme_constant_override("separation", 5)
		scroll.add_child(shop_rows)
		add_child(scroll)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size", 12)
	feedback.add_theme_color_override("font_color", MenuArt.BRASS)
	add_child(feedback)
	_refresh()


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
	_clear(grid)
	_clear(quickbar)
	var names: Array = inventory.items.keys()
	names.sort()
	if not inventory.items.has(selected_item):
		selected_item = str(names[0]) if not names.is_empty() else ""
	var rows := maxi(MINIMUM_CELLS, ceili(float(names.size()) / GRID_COLUMNS) * GRID_COLUMNS)
	for index in rows:
		var item := str(names[index]) if index < names.size() else ""
		var cell := _slot(grid, item)
		if not item.is_empty():
			cell.pressed.connect(_select.bind(item))
	for index in Inventory.SLOT_COUNT:
		var cell := _slot(quickbar, inventory.slots[index], index)
		cell.pressed.connect(assign_slot.bind(index))
	_select(selected_item)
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
		selection.text += "  ·  %d KM resale" % inventory.resale_price(item)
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
	entry.add_child(price)
	if can_steal:
		var steal := Button.new()
		steal.disabled = inventory.claimed.has(_theft_id(product[0]))
		steal.text = "Taken" if steal.disabled else "Steal"
		steal.pressed.connect(_steal_product.bind(product[0], steal))
		entry.add_child(steal)


func _section(title: String) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 12)
	label.modulate = MenuArt.BRASS
	add_child(label)


func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
