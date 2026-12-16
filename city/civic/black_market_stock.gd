extends RefCounted

const LONGLINE := "Longline grapple"
const WINCH := "Ratchet grapple"
const HOODED_LAMP := "Hooded flashlight"
const GLOVES := "Climbing gloves"
const SOFT_POUCH := "Padded hook pouch"
const SLING := "Pebble sling"
const FELT := "Felt soles"
const PICKS := "Tuned picks"
const PISTOL := "Pistol"
const SHOTGUN := "Shotgun"
const RIFLE := "Rifle"
const AMMO := {"pistol": "Pistol rounds", "shotgun": "Shotgun shells", "rifle": "Rifle rounds"}
const WEAPONS := {PISTOL: "pistol", SHOTGUN: "shotgun", RIFLE: "rifle"}

const GOODS := {
	"Pistol rounds": [1, 36, "One pistol round."],
	"Shotgun shells": [2, 20, "One shotgun shell."],
	"Rifle rounds": [2, 42, "One rifle round."],
	PISTOL: [38, 1, "Compact sidearm. Quick reload. Equip in a quick slot."],
	SHOTGUN: [62, 1, "Short-range spread and heavy recoil. Equip in a quick slot."],
	RIFLE: [82, 1, "Longer reach and continuous fire. Equip in a quick slot."],
	"Grappling hook": [26, 2, "Standard hook and rope."],
	"Flashlight": [12, 2, "Wide handheld beam."],
	"Lockpick": [12, 2, "Required for locked entrances."],
	LONGLINE: [54, 1, "Reaches 62 m. Assign it to a quick slot."],
	WINCH: [68, 1, "Hauls you faster and keeps a 48 m line. Assign it to a quick slot."],
	HOODED_LAMP: [23, 1, "Narrower, dimmer beam. Guards are less likely to notice it outside their beam."],
	GLOVES: [28, 1, "Climb attached ropes faster while these are in your backpack."],
	SOFT_POUCH: [25, 1, "Dampens the noise of a hook landing. Works from your backpack."],
	SLING: [22, 1, "Throws pebbles farther and makes impacts louder. Works from your backpack."],
	FELT: [18, 1, "Quieter footsteps and landings. Works from your backpack."],
	PICKS: [24, 1, "Faster lockpicking. Carry them and equip a lockpick."],
}

static func is_hook(item: String) -> bool:
	return item in ["Grappling hook", LONGLINE, WINCH]


static func is_lamp(item: String) -> bool:
	return item in ["Flashlight", HOODED_LAMP]


static func description(item: String) -> String:
	var goods: Array = GOODS.get(item, [])
	return goods[2] if not goods.is_empty() else ""


static func restock() -> Dictionary:
	var stock := {}
	for item: String in GOODS:
		stock[item] = GOODS[item][1]
	return stock



static func weapon_kind(item: String) -> String:
	return WEAPONS.get(item, "")
