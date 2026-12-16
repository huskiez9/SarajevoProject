extends RefCounted

signal changed

enum Purchase { BOUGHT, TOO_EXPENSIVE, SAVE_FAILED, ALREADY_OWNED }

const SAVE_PATH := "user://inventory.cfg"
const STARTING_CASH := 32
const SLOT_COUNT := 3
const Stock := preload("res://city/civic/black_market_stock.gd")
const MarketUpgrades := preload("res://city/civic/market_upgrades.gd")
const Heists := preload("res://city/civic/landmark_heists.gd")
const HouseLoot := preload("res://city/civic/house_loot.gd")
const Sprites := preload("res://city/ui/tool_sprites.gd")

var saves_directory := "user://saves"
var working_path := SAVE_PATH
var cash := STARTING_CASH
var detained := false
var fatal_detention := false
var items: Dictionary[String, int] = {}
var slots := PackedStringArray(Sprites.START_TOOLS)
var claimed: Dictionary[String, bool] = {}
var stolen: Dictionary[String, int] = {}
var scored_night := 0
var night_score := 0
var last_night_score := 0
var best_night_score := 0
var forfeited_night := 0
var current_day := 1
var vendor_stocks: Dictionary = {}
var vendor_night := 0


func load_values() -> void:
	var config := ConfigFile.new()
	config.load(working_path)
	_apply_values(config)


func _apply_values(config: ConfigFile) -> void:
	items.clear()
	claimed.clear()
	detained = config.get_value("inventory", "detained", false) == true
	fatal_detention = detained and config.get_value("inventory", "fatal_detention", false) == true
	slots = PackedStringArray(Sprites.START_TOOLS)
	if not config.get_value("inventory", "starter_tools_initialized", false):
		for tool: String in Sprites.START_TOOLS:
			items[tool] = 1
	cash = STARTING_CASH
	var balance: Variant = config.get_value("inventory", "cash", STARTING_CASH)
	if balance is int and balance >= 0:
		cash = balance
	var saved_items: Variant = config.get_value("inventory", "items", {})
	if saved_items is Dictionary:
		for item: Variant in saved_items:
			var count: Variant = saved_items[item]
			if item is String and not item.is_empty() and count is int and count > 0:
				items[item] = count
	var saved_slots: Variant = config.get_value("inventory", "slots", PackedStringArray())
	if saved_slots is PackedStringArray:
		slots.fill("")
		for i in mini(saved_slots.size(), SLOT_COUNT):
			if items.has(saved_slots[i]) and not slots.has(saved_slots[i]):
				slots[i] = saved_slots[i]
	if not config.get_value("inventory", "starter_tools_initialized", false):
		for tool: String in Sprites.START_TOOLS:
			var empty := slots.find("")
			if empty >= 0 and not slots.has(tool):
				slots[empty] = tool
	var collected: Variant = config.get_value("inventory", "claimed", {})
	if collected is Dictionary:
		for id: Variant in collected:
			if id is String and collected[id] == true:
				claimed[id] = true
	stolen.clear()
	var saved_stolen: Variant = null
	if config.has_section_key("inventory", "stolen"):
		saved_stolen = config.get_value("inventory", "stolen")
	if saved_stolen is Dictionary:
		for item: Variant in saved_stolen:
			if item is String and saved_stolen[item] is int and saved_stolen[item] > 0 and items.has(item):
				stolen[item] = mini(items[item], saved_stolen[item])
	elif saved_stolen == null:
		_restore_stolen_from_claims()
	var legacy_night := int(config.get_value("inventory", "sale_night", 0))
	scored_night = maxi(0, int(config.get_value("inventory", "scored_night", legacy_night)))
	var legacy_score := int(config.get_value("inventory", "night_sales", 0))
	night_score = maxi(0, int(config.get_value("inventory", "night_score", legacy_score)))
	current_day = maxi(1, int(config.get_value("inventory", "current_day", legacy_night + 1)))
	var legacy_target := maxi(0, int(config.get_value("inventory", "previous_night_score", 0)))
	last_night_score = maxi(0, int(config.get_value("inventory", "last_night_score",
		night_score if scored_night == current_day - 1 else legacy_target)))
	var legacy_best := maxi(legacy_target, night_score if scored_night < current_day else 0)
	best_night_score = maxi(last_night_score, int(config.get_value("inventory", "best_night_score", legacy_best)))
	forfeited_night = maxi(0, int(config.get_value("inventory", "forfeited_night", 0)))
	var saved_upgrades: Variant = config.get_value("inventory", "upgrades", {})
	if saved_upgrades is Dictionary:
		for id: String in MarketUpgrades.OFFERS:
			if saved_upgrades.get(id, false) == true:
				var item: String = MarketUpgrades.OFFERS[id].name
				items[item] = maxi(1, items.get(item, 0))
	vendor_night = int(config.get_value("inventory", "vendor_night", 0))
	var saved_stock: Variant = config.get_value("inventory", "vendor_stocks", {})
	vendor_stocks = saved_stock if saved_stock is Dictionary else {}
	if not config.get_value("inventory", "weapon_stock_added", false):
		for stock: Variant in vendor_stocks.values():
			if stock is Dictionary:
				for item: String in Stock.WEAPONS:
					stock[item] = int(Stock.GOODS[item][1])
	if not config.get_value("inventory", "ammo_stock_added", false):
		for stock: Variant in vendor_stocks.values():
			if stock is Dictionary:
				for item: String in Stock.AMMO.values():
					stock[item] = int(Stock.GOODS[item][1])
	changed.emit()


func _restore_stolen_from_claims() -> void:
	for id in claimed:
		var item := ""
		var parts := id.split(":")
		if parts.size() == 2 and parts[0] == "landmark-heist":
			var job := parts[1].to_int() - 1
			if job >= 0 and job < Heists.JOBS.size():
				item = Heists.JOBS[job][1]
		elif id.begins_with("mosque:bascarsija:shoes:"):
			item = "Shoes"
		elif parts.size() == 3 and parts[0] == "stall":
			item = parts[2]
		elif parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int() and parts[1].to_int() in [0, 2]:
			item = HouseLoot.entry(parts[0].to_int(), parts[1].to_int())[0]
		if items.has(item) and stolen.get(item, 0) < items[item]:
			stolen[item] = stolen.get(item, 0) + 1


func buy(item: String, price: int) -> Purchase:
	if price > cash:
		return Purchase.TOO_EXPENSIVE
	var next_items := items.duplicate()
	next_items[item] = next_items.get(item, 0) + 1
	if not _save(cash - price, next_items, slots, claimed):
		return Purchase.SAVE_FAILED
	cash -= price
	items = next_items
	changed.emit()
	return Purchase.BOUGHT


func consume_round(item: String) -> bool:
	if item not in Stock.AMMO.values():
		return false
	var count := int(items.get(item, 0))
	if count <= 0:
		return false
	var next_items := items.duplicate()
	var assigned := slots.duplicate()
	if count == 1:
		next_items.erase(item)
		var slot := assigned.find(item)
		if slot >= 0:
			assigned[slot] = ""
	else:
		next_items[item] = count - 1
	var next_stolen := stolen.duplicate()
	if next_stolen.has(item):
		var remaining := mini(int(next_stolen[item]), count - 1)
		if remaining <= 0:
			next_stolen.erase(item)
		else:
			next_stolen[item] = remaining
	var config := _inventory_config(cash, next_items, assigned, claimed)
	config.set_value("inventory", "stolen", next_stolen)
	if not _write_config(config, working_path):
		return false
	items = next_items
	slots = assigned
	stolen = next_stolen
	changed.emit()
	return true


func begin_detention(night := 0, fatal := false) -> bool:
	if night > 0:
		forfeited_night = night
		if scored_night == night:
			night_score = 0
	fatal_detention = fatal_detention or fatal
	detained = true
	return _save(cash, items, slots, claimed)


func confiscate_cash() -> bool:
	var remaining := items
	var assigned := slots
	if fatal_detention:
		remaining = {}
		for tool: String in Sprites.START_TOOLS:
			remaining[tool] = 1
		assigned = PackedStringArray(Sprites.START_TOOLS)
	var config := _inventory_config(0, remaining, assigned, claimed)
	config.set_value("inventory", "detained", false)
	config.set_value("inventory", "fatal_detention", false)
	if fatal_detention:
		config.set_value("inventory", "stolen", {})
	if not _write_config(config, working_path):
		return false
	cash = 0
	detained = false
	if fatal_detention:
		items = remaining
		slots = assigned
		stolen.clear()
	fatal_detention = false
	changed.emit()
	return true


func earn_cash(id: String, amount: int) -> bool:
	return amount > 0 and record_activity(id, amount)


func record_activity(id: String, amount := 0) -> bool:
	if amount < 0 or claimed.has(id):
		return false
	var next_claims := claimed.duplicate()
	next_claims[id] = true
	if not _save(cash + amount, items, slots, next_claims):
		return false
	cash += amount
	claimed = next_claims
	changed.emit()
	return true


func pay_fare(fare: int) -> bool:
	if fare <= 0 or cash < fare or not _save(cash - fare, items, slots, claimed):
		return false
	cash -= fare
	changed.emit()
	return true


func assign(item: String, slot: int) -> bool:
	if not items.has(item) or slot < 0 or slot >= SLOT_COUNT:
		return false
	var next_slots := slots.duplicate()
	var current_slot := next_slots.find(item)
	if current_slot == slot:
		next_slots[slot] = ""
	else:
		if current_slot >= 0:
			next_slots[current_slot] = next_slots[slot]
		next_slots[slot] = item
	if not _save(cash, items, next_slots, claimed):
		return false
	slots = next_slots
	changed.emit()
	return true


func collect(id: String, item: String, night: int) -> bool:
	if item.is_empty() or claimed.has(id):
		return false
	var next_items := items.duplicate()
	next_items[item] = next_items.get(item, 0) + 1
	var next_claims := claimed.duplicate()
	next_claims[id] = true
	var next_stolen := stolen.duplicate()
	next_stolen[item] = next_stolen.get(item, 0) + 1
	var config := _inventory_config(cash, next_items, slots, next_claims)
	config.set_value("inventory", "stolen", next_stolen)
	var counts_for_record := night > 0 and night != forfeited_night
	var score := score_for_night(night) + sell_price(item)
	if counts_for_record:
		config.set_value("inventory", "scored_night", night)
		config.set_value("inventory", "night_score", score)
	if not _write_config(config, working_path):
		return false
	if counts_for_record:
		scored_night = night
		night_score = score
	stolen = next_stolen
	items = next_items
	claimed = next_claims
	changed.emit()
	return true


func resale_price(item: String) -> int:
	for job in Heists.JOBS.size():
		if Heists.JOBS[job][1] == item:
			return 45 + job * 12
	return 12 if item == "Old silver coin" else 8


func stolen_value() -> int:
	var total := 0
	for item in stolen:
		total += resale_price(item) * stolen[item]
	return total


func score_for_night(night: int) -> int:
	return night_score if scored_night == night and forfeited_night != night else 0


func advance_day(day: int) -> void:
	if day > current_day:
		if current_day != forfeited_night:
			var completed_score := score_for_night(current_day)
			best_night_score = maxi(best_night_score, completed_score)
			last_night_score = completed_score if day == current_day + 1 else 0
		else:
			last_night_score = 0
		scored_night = 0
		night_score = 0
	current_day = day
	_save(cash, items, slots, claimed)


func sell_price(item: String) -> int:
	if Stock.GOODS.has(item):
		return maxi(1, floori(float(Stock.GOODS[item][0]) * .55))
	return resale_price(item)


func buy_price(item: String) -> int:
	if Stock.GOODS.has(item):
		return int(Stock.GOODS[item][0])
	return ceili(sell_price(item) * 1.6)


func market_stock(site: int, night: int) -> Dictionary:
	var saved: Variant = vendor_stocks.get(site)
	if vendor_night == night and saved is Dictionary:
		return saved.duplicate()
	return Stock.restock()


func trade(site: int, night: int, cart: Dictionary, buying: bool) -> Purchase:
	if site < 0 or night < 1 or cart.is_empty():
		return Purchase.SAVE_FAILED
	var stock := market_stock(site, night)
	var contents := items.duplicate()
	var assigned := slots.duplicate()
	var marked := stolen.duplicate()
	var total := 0
	for item: String in cart:
		var count: int = cart[item]
		if count <= 0 or count > int(stock.get(item, 0) if buying else contents.get(item, 0)):
			return Purchase.SAVE_FAILED
		total += count * (buy_price(item) if buying else sell_price(item))
		if buying:
			contents[item] = int(contents.get(item, 0)) + count
			stock[item] -= count
			if stock[item] == 0:
				stock.erase(item)
		else:
			stock[item] = int(stock.get(item, 0)) + count
			contents[item] -= count
			var still_stolen := maxi(0, int(marked.get(item, 0)) - count)
			if still_stolen > 0:
				marked[item] = still_stolen
			else:
				marked.erase(item)
			if contents[item] == 0:
				contents.erase(item)
				var slot := assigned.find(item)
				if slot >= 0:
					assigned[slot] = ""
	var balance := cash + (-total if buying else total)
	if balance < 0:
		return Purchase.TOO_EXPENSIVE
	var next_vendors := vendor_stocks.duplicate() if vendor_night == night else {}
	next_vendors[site] = stock
	var config := _inventory_config(balance, contents, assigned, claimed)
	config.set_value("inventory", "stolen", marked)
	config.set_value("inventory", "vendor_night", night)
	config.set_value("inventory", "vendor_stocks", next_vendors)
	if not _write_config(config, working_path):
		return Purchase.SAVE_FAILED
	cash = balance
	items = contents
	slots = assigned
	stolen = marked
	vendor_night = night
	vendor_stocks = next_vendors
	changed.emit()
	return Purchase.BOUGHT


func list_saves() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(saves_directory):
		return entries
	var files := DirAccess.get_files_at(saves_directory)
	files.sort()
	files.reverse()
	for filename in files:
		if not filename.begins_with("save-") or not filename.ends_with(".cfg"):
			continue
		var id := filename.get_basename().trim_prefix("save-")
		if not id.is_valid_int():
			continue
		var config := read_save(int(id))
		if config != null:
			entries.append({"id": int(id), "time": str(config.get_value("world", "saved_at", ""))})
	return entries


func read_save(id: int) -> ConfigFile:
	var config := ConfigFile.new()
	if config.load(saves_directory.path_join("save-%09d.cfg" % id)) != OK:
		return null
	return config if config.has_section_key("world", "position") else null


func add_save(world: Dictionary) -> bool:
	var folder := ProjectSettings.globalize_path(saves_directory)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	var id := 1
	for entry in list_saves():
		id = maxi(id, entry.id + 1)
	while FileAccess.file_exists(saves_directory.path_join("save-%09d.cfg" % id)):
		id += 1
	var config := _inventory_config(cash, items, slots, claimed)
	for key: String in world:
		config.set_value("world", key, world[key])
	config.set_value("world", "saved_at", Time.get_datetime_string_from_system(false, true))
	return _write_config(config, saves_directory.path_join("save-%09d.cfg" % id))


func restore_save(config: ConfigFile) -> bool:
	var saved_day := int(config.get_value("world", "day", config.get_value("inventory", "current_day", 1)))
	var record := int(config.get_value("inventory", "best_night_score", 0))
	var saved_score_night := int(config.get_value("inventory", "scored_night", 0))
	if not config.has_section_key("inventory", "best_night_score"):
		record = int(config.get_value("inventory", "previous_night_score", 0))
		if saved_score_night < saved_day:
			record = maxi(record, int(config.get_value("inventory", "night_score", 0)))
	config.set_value("inventory", "best_night_score", maxi(best_night_score, record))
	if forfeited_night > 0 and saved_day == forfeited_night:
		config.set_value("inventory", "forfeited_night", forfeited_night)
		config.set_value("inventory", "night_score", 0)
	if not _write_config(config, working_path):
		return false
	_apply_values(config)
	return true


func _save(balance: int, contents: Dictionary, assigned: PackedStringArray, collected: Dictionary) -> bool:
	return _write_config(_inventory_config(balance, contents, assigned, collected), working_path)


func _inventory_config(balance: int, contents: Dictionary, assigned: PackedStringArray,
		collected: Dictionary) -> ConfigFile:
	var config := ConfigFile.new()
	config.set_value("inventory", "cash", balance)
	config.set_value("inventory", "detained", detained)
	config.set_value("inventory", "fatal_detention", fatal_detention)
	config.set_value("inventory", "items", contents)
	config.set_value("inventory", "slots", assigned)
	config.set_value("inventory", "starter_tools_initialized", true)
	config.set_value("inventory", "claimed", collected)
	config.set_value("inventory", "vendor_night", vendor_night)
	config.set_value("inventory", "vendor_stocks", vendor_stocks)
	config.set_value("inventory", "weapon_stock_added", true)
	config.set_value("inventory", "ammo_stock_added", true)
	config.set_value("inventory", "stolen", stolen)
	config.set_value("inventory", "scored_night", scored_night)
	config.set_value("inventory", "night_score", night_score)
	config.set_value("inventory", "last_night_score", last_night_score)
	config.set_value("inventory", "best_night_score", best_night_score)
	config.set_value("inventory", "forfeited_night", forfeited_night)
	config.set_value("inventory", "current_day", current_day)
	return config


func _write_config(config: ConfigFile, path: String) -> bool:
	var temporary := path + ".tmp"
	var error := config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
			ProjectSettings.globalize_path(path))
	if error != OK:
		push_warning("Inventory could not be saved: %s" % error_string(error))
	return error == OK
