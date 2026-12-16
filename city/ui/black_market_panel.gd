extends VBoxContainer

const Tools := preload("res://city/ui/tool_sprites.gd")
const Inventory := preload("res://city/ui/inventory.gd")
const Stock := preload("res://city/civic/black_market_stock.gd")
const Sprites := preload("res://city/ui/item_sprites.gd")
const MenuArt := preload("res://city/ui/menu_art.gd")
const RECEIPT := preload("res://city/audio/market_sale.wav")


class TradeLane extends PanelContainer:
	var accepts_drop: Callable
	var handle_drop: Callable
	var side: int

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return accepts_drop.call(side, data)

	func _drop_data(_position: Vector2, data: Variant) -> void:
		handle_drop.call(side, data)


class TradeRow extends Button:
	var trade_data: Dictionary
	var accepts_drop: Callable
	var handle_drop: Callable

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return accepts_drop.call(trade_data.side, data)

	func _drop_data(_position: Vector2, data: Variant) -> void:
		handle_drop.call(trade_data.side, data)

	func _get_drag_data(_position: Vector2) -> Variant:
		var preview := Label.new()
		preview.text = trade_data.item
		set_drag_preview(preview)
		return trade_data


const BACKPACK := 0
const DEALER := 1
var inventory: Inventory
var site: int
var night: int
var purchases := {}
var sales := {}
var wallet: Label
var status: Label
var inspection: Label
var buy_button: Button
var sell_button: Button
var stock_rows: Array[VBoxContainer] = []
var cart_rows: Array[VBoxContainer] = []
var panels: GridContainer
var receipt := AudioStreamPlayer.new()


func setup(model: Inventory, dealer: int, date: int, height: float) -> void:
	inventory = model
	site = dealer
	night = date
	receipt.stream = RECEIPT
	receipt.volume_db = -15.0
	add_child(receipt)
	wallet = Label.new()
	wallet.modulate = MenuArt.STAMP_INK
	add_child(wallet)
	var help := Label.new()
	help.text = "Click or drag to stage a trade. Shift-click ammo to stage up to five. Esc leaves the counter."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(help)
	panels = GridContainer.new()
	panels.columns = 2
	panels.add_theme_constant_override("h_separation", 10)
	add_child(panels)
	_add_lane("Backpack", BACKPACK, height)
	_add_lane("Dealer stock", DEALER, height)
	var actions := HBoxContainer.new()
	add_child(actions)
	buy_button = _action(actions, _commit.bind(true))
	sell_button = _action(actions, _commit.bind(false))
	inspection = Label.new()
	inspection.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inspection.modulate = MenuArt.PAPER
	add_child(inspection)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.modulate = MenuArt.BRASS
	add_child(status)
	_refresh()
	focus_first()


func set_available_width(width: float) -> void:
	panels.columns = 2 if width >= 540.0 else 1


func focus_first() -> void:
	for container in stock_rows:
		if container.get_child_count() > 0:
			(container.get_child(0) as Button).grab_focus()
			return


func _add_lane(title: String, side: int, height: float) -> void:
	var lane := TradeLane.new()
	lane.side = side
	lane.accepts_drop = accepts
	lane.handle_drop = drop_item
	lane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lane.add_theme_stylebox_override("panel", MenuArt.steel_frame(MenuArt.STEEL_NORMAL))
	panels.add_child(lane)
	var body := VBoxContainer.new()
	lane.add_child(body)
	var title_row := Label.new()
	title_row.text = title.to_upper()
	title_row.modulate = MenuArt.BRASS
	body.add_child(title_row)
	var list := ScrollContainer.new()
	list.custom_minimum_size.y = clampf(height, 114.0, 236.0)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	body.add_child(list)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(rows)
	stock_rows.append(rows)
	var divider := Label.new()
	divider.text = "TO BUY" if side == BACKPACK else "TO SELL"
	divider.modulate = MenuArt.ICE_BLUE
	body.add_child(divider)
	var cart_scroll := ScrollContainer.new()
	cart_scroll.custom_minimum_size.y = 85.0
	cart_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cart_scroll.follow_focus = true
	body.add_child(cart_scroll)
	var staged := VBoxContainer.new()
	staged.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cart_scroll.add_child(staged)
	cart_rows.append(staged)


func _action(parent: Container, action: Callable) -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _refresh() -> void:
	var focus := get_viewport().gui_get_focus_owner() as TradeRow
	var old_focus: Dictionary = focus.trade_data if is_instance_valid(focus) else {}
	var stock := inventory.market_stock(site, night)
	_fill(stock_rows[BACKPACK], inventory.items, BACKPACK, false)
	_fill(stock_rows[DEALER], stock, DEALER, false)
	_fill(cart_rows[BACKPACK], purchases, BACKPACK, true)
	_fill(cart_rows[DEALER], sales, DEALER, true)
	var buy_total := _total(purchases, true)
	var sell_total := _total(sales, false)
	wallet.text = "On hand  %d KM" % inventory.cash
	buy_button.text = "Buy · %d KM" % buy_total
	buy_button.disabled = buy_total <= 0 or buy_total > inventory.cash
	buy_button.modulate = MenuArt.ICE_BLUE if not buy_button.disabled else Color.WHITE
	sell_button.text = "Sell · %d KM" % sell_total
	sell_button.disabled = sell_total <= 0
	sell_button.modulate = MenuArt.STAMP_INK if not sell_button.disabled else Color.WHITE
	if buy_total > inventory.cash:
		status.text = "Short %d KM. Sell goods first or remove an item." % (buy_total - inventory.cash)
	if not old_focus.is_empty():
		_restore_row_focus(old_focus)


func _restore_row_focus(data: Dictionary) -> void:
	var side: int = data.side
	var rows := cart_rows[side] if data.staged else stock_rows[side]
	for row: TradeRow in rows.get_children():
		if row.trade_data.item == data.item:
			row.grab_focus()
			return
	if rows.get_child_count() > 0:
		(rows.get_child(0) as Button).grab_focus()
	else:
		focus_first()


func _fill(rows: VBoxContainer, contents: Dictionary, side: int, staged: bool) -> void:
	var offset := (sales if side == BACKPACK else purchases) if not staged else {}
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var names := contents.keys()
	names.sort()
	if side == DEALER and not staged:
		var paired: Array = []
		for weapon: String in Stock.WEAPONS:
			var ammunition: String = Stock.AMMO[Stock.WEAPONS[weapon]]
			for item: String in [weapon, ammunition]:
				if names.has(item):
					names.erase(item)
					paired.append(item)
		paired.append_array(names)
		names = paired
	for item: String in names:
		if item in Tools.START_TOOLS:
			continue
		var count := int(contents[item]) - int(offset.get(item, 0))
		if count <= 0:
			continue
		var buying := (side == DEALER) != staged
		var unit := inventory.buy_price(item) if buying else inventory.sell_price(item)
		var row := TradeRow.new()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 36.0
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.icon = Sprites.texture_for(item)
		row.add_theme_constant_override("icon_max_width", 24)
		row.text = "%s ×%d · %d KM" % [item, count, unit]
		var detail := Stock.description(item)
		row.tooltip_text = "%s · %d KM each" % [item, unit] if detail.is_empty() else "%s · %d KM each\n%s" % [item, unit, detail]
		row.trade_data = {"side": side, "item": item, "staged": staged}
		row.accepts_drop = accepts
		row.handle_drop = drop_item
		row.pressed.connect(drop_item.bind(1 - side, row.trade_data))
		row.focus_entered.connect(_inspect.bind(item, unit))
		row.mouse_entered.connect(_inspect.bind(item, unit))
		rows.add_child(row)


func _inspect(item: String, unit: int) -> void:
	var detail := Stock.description(item)
	inspection.text = "%s · %d KM each" % [item, unit]
	if not detail.is_empty():
		inspection.text += " · " + detail


func accepts(side: int, data: Variant) -> bool:
	return data is Dictionary and data.has("side") and data.has("item") and data.has("staged") and side != data.side


func drop_item(side: int, data: Dictionary) -> void:
	if not accepts(side, data):
		return
	var item: String = data.item
	var source: int = data.side
	var cart := (purchases if source == BACKPACK else sales) if data.staged else (sales if source == BACKPACK else purchases)
	var count := int(cart.get(item, 0))
	var step := 5 if item in Stock.AMMO.values() and Input.is_physical_key_pressed(KEY_SHIFT) else 1
	if data.staged:
		if count <= step:
			cart.erase(item)
		else:
			cart[item] = count - step
	else:
		var available := inventory.items if source == BACKPACK else inventory.market_stock(site, night)
		if count >= int(available.get(item, 0)):
			return
		cart[item] = mini(count + step, int(available.get(item, 0)))
	status.text = ""
	_refresh()


func _total(cart: Dictionary, buying: bool) -> int:
	var total := 0
	for item: String in cart:
		total += int(cart[item]) * (inventory.buy_price(item) if buying else inventory.sell_price(item))
	return total


func _commit(buying: bool) -> void:
	var cart := purchases if buying else sales
	var total := _total(cart, buying)
	match inventory.trade(site, night, cart, buying):
		Inventory.Purchase.BOUGHT:
			cart.clear()
			status.text = "Bought gear · −%d KM" % total if buying else "Sold goods · +%d KM" % total
			receipt.play()
		Inventory.Purchase.TOO_EXPENSIVE:
			status.text = "Short %d KM." % (total - inventory.cash)
		_:
			status.text = "Trade could not be saved. Your inventory and KM are unchanged."
	_refresh()
