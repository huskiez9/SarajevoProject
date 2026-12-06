extends RefCounted

signal changed

enum Purchase { BOUGHT, TOO_EXPENSIVE, SAVE_FAILED }

const SAVE_PATH := "user://inventory.cfg"
const STARTING_CASH := 32
const SLOT_COUNT := 3
const Sprites := preload("res://city/ui/tool_sprites.gd")

var cash := STARTING_CASH
var items: Dictionary[String, int] = {}
var slots := PackedStringArray(Sprites.START_TOOLS)
var claimed: Dictionary[String, bool] = {}


func load_values() -> void:
	var config := ConfigFile.new()
	for tool: String in Sprites.START_TOOLS:
		items[tool] = 1
	if config.load(SAVE_PATH) != OK:
		return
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
	changed.emit()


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


func collect(id: String, item: String, money: int) -> bool:
	if claimed.has(id):
		return false
	var next_items := items.duplicate()
	if not item.is_empty():
		next_items[item] = next_items.get(item, 0) + 1
	var next_claims := claimed.duplicate()
	next_claims[id] = true
	if not _save(cash + money, next_items, slots, next_claims):
		return false
	cash += money
	items = next_items
	claimed = next_claims
	changed.emit()
	return true


func _save(balance: int, contents: Dictionary, assigned: PackedStringArray, collected: Dictionary) -> bool:
	var config := ConfigFile.new()
	config.set_value("inventory", "cash", balance)
	config.set_value("inventory", "items", contents)
	config.set_value("inventory", "slots", assigned)
	config.set_value("inventory", "starter_tools_initialized", true)
	config.set_value("inventory", "claimed", collected)
	var temporary := SAVE_PATH + ".tmp"
	var error := config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
			ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		push_warning("Inventory could not be saved: %s" % error_string(error))
	return error == OK
