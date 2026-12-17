class_name Cosmetics
extends RefCounted
## The wardrobe catalogue: three slots per character, a handful of things to buy with studs.
##   suit   a colour for the white suit          gloves   a colour for the hands          hat   a funny hat
## "" (nothing) is always the standard look and is free. Owned ids live in Profile.owned (shared by the crew),
## what each character wears lives in Profile.look. To add something, add a line to ITEMS (hats also need a
## builder in AstronautModel._build_hat).

const SLOTS := ["suit", "gloves", "hat"]
const SLOT_TITLES := {"suit": "Suit colour", "gloves": "Gloves", "hat": "Funny hat"}

## id -> {slot, name, cost, color (suit and gloves)}
const ITEMS := {
	"suit_red": {"slot": "suit", "name": "Rocket red", "cost": 20, "color": Color(0.95, 0.35, 0.33)},
	"suit_blue": {"slot": "suit", "name": "Ocean blue", "cost": 20, "color": Color(0.45, 0.65, 0.98)},
	"suit_green": {"slot": "suit", "name": "Slime green", "cost": 20, "color": Color(0.5, 0.88, 0.5)},
	"suit_pink": {"slot": "suit", "name": "Bubblegum pink", "cost": 20, "color": Color(1.0, 0.62, 0.8)},
	"suit_gold": {"slot": "suit", "name": "Gold star", "cost": 40, "color": Color(1.0, 0.82, 0.3)},
	"suit_purple": {"slot": "suit", "name": "Galaxy purple", "cost": 30, "color": Color(0.66, 0.5, 0.95)},
	"gloves_red": {"slot": "gloves", "name": "Red gloves", "cost": 10, "color": Color(0.9, 0.2, 0.2)},
	"gloves_yellow": {"slot": "gloves", "name": "Yellow gloves", "cost": 10, "color": Color(1.0, 0.85, 0.2)},
	"gloves_green": {"slot": "gloves", "name": "Green gloves", "cost": 10, "color": Color(0.25, 0.8, 0.35)},
	"gloves_pink": {"slot": "gloves", "name": "Pink gloves", "cost": 10, "color": Color(1.0, 0.5, 0.75)},
	"gloves_black": {"slot": "gloves", "name": "Ninja gloves", "cost": 15, "color": Color(0.12, 0.12, 0.15)},
	"hat_party": {"slot": "hat", "name": "Party hat", "cost": 25},
	"hat_chef": {"slot": "hat", "name": "Chef hat", "cost": 25},
	"hat_propeller": {"slot": "hat", "name": "Propeller beanie", "cost": 35},
	"hat_cowboy": {"slot": "hat", "name": "Cowboy hat", "cost": 30},
	"hat_crown": {"slot": "hat", "name": "Royal crown", "cost": 50},
}


## The ids that can go in `slot`, standard look ("") first.
static func options(slot: String) -> Array:
	var out: Array = [""]
	for id in ITEMS:
		if ITEMS[id]["slot"] == slot:
			out.append(id)
	return out


static func item_name(id: String) -> String:
	return "Standard" if id == "" else str(ITEMS[id]["name"])


static func cost(id: String) -> int:
	return 0 if id == "" else int(ITEMS[id]["cost"])


static func color_of(id: String, fallback: Color) -> Color:
	return ITEMS[id]["color"] if id != "" and ITEMS[id].has("color") else fallback


## Buy `id` (if the wallet can pay). True when it is owned afterwards.
static func buy(id: String) -> bool:
	Profile.ensure()
	if id == "" or Profile.owns(id):
		return true
	if not Profile.spend(cost(id)):
		return false
	Profile.give(id)
	return true


## Put `id` (or "" for the standard look) in `slot` of `role_key` if it is owned. True when it is worn afterwards.
static func equip(role_key: String, slot: String, id: String) -> bool:
	if id != "" and (not Profile.owns(id) or str(ITEMS[id]["slot"]) != slot):
		return false
	Profile.wear(role_key, slot, id)
	return true
