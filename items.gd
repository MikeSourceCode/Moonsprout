class_name Items
extends RefCounted
## The list of every item in the game. To add an item, add one line to DEFS: nothing else needs
## to change (the inventory, the panel and saving all read from here).
##
## An item is identified by its id string, e.g. "ration_pack". Saves store the id, so NEVER rename
## an id that has shipped: change its display "name" instead.
##
## DEFS fields: name (shown to the player), category (one of CATEGORIES), stack (max per slot,
## DEFAULT_STACK when left out), color (icon tile), glyph (one or two letters on the tile).

const DEFAULT_STACK := 16
const CATEGORIES := ["Storage", "Food", "Materials", "Life support", "Rare"]

const DEFS := {
	# Storage
	"equipment_crate": {"name": "Equipment crate", "category": "Storage", "stack": 4, "color": Color(0.85, 0.5, 0.15), "glyph": "EC"},
	"suit_parts": {"name": "Spare suit parts", "category": "Storage", "color": Color(0.7, 0.72, 0.78), "glyph": "SP"},
	"sample_container": {"name": "Sample container", "category": "Storage", "color": Color(0.45, 0.75, 0.85), "glyph": "SC"},
	"battery": {"name": "Battery", "category": "Storage", "color": Color(0.95, 0.8, 0.2), "glyph": "BA"},
	# Food
	"ration_pack": {"name": "Ration pack", "category": "Food", "color": Color(0.35, 0.7, 0.4), "glyph": "RP"},
	"freeze_dried_meal": {"name": "Freeze-dried meal", "category": "Food", "color": Color(0.8, 0.6, 0.35), "glyph": "FM"},
	"sprout": {"name": "Moon sprout", "category": "Food", "color": Color(0.55, 0.9, 0.35), "glyph": "MS"},
	"hot_meal": {"name": "Hot meal", "category": "Food", "stack": 8, "color": Color(1.0, 0.6, 0.25), "glyph": "HM"},
	"seed_tray": {"name": "Seed tray (empty)", "category": "Food", "color": Color(0.5, 0.4, 0.25), "glyph": "ST"},
	# Materials
	"aluminium_strut": {"name": "Aluminium strut", "category": "Materials", "color": Color(0.78, 0.8, 0.84), "glyph": "AS"},
	"solar_panel": {"name": "Solar panel", "category": "Materials", "stack": 4, "color": Color(0.25, 0.35, 0.7), "glyph": "SO"},
	"fastener_box": {"name": "Fastener box", "category": "Materials", "color": Color(0.6, 0.6, 0.6), "glyph": "FB"},
	"sealant_tube": {"name": "Sealant tube", "category": "Materials", "color": Color(0.9, 0.9, 0.9), "glyph": "SE"},
	"scrap": {"name": "Drone scrap", "category": "Materials", "color": Color(0.55, 0.45, 0.4), "glyph": "DS"},
	# Life support
	"oxygen_canister": {"name": "Oxygen canister", "category": "Life support", "color": Color(0.55, 0.8, 0.95), "glyph": "O2"},
	"water_tank": {"name": "Water tank", "category": "Life support", "stack": 8, "color": Color(0.3, 0.55, 0.9), "glyph": "H2"},
	"filter_cartridge": {"name": "Filter cartridge", "category": "Life support", "color": Color(0.6, 0.5, 0.7), "glyph": "FC"},
	# Finds of the other planets (scattered on the ground, see stage_def.gd "finds")
	"iron_ore": {"name": "Iron ore", "category": "Materials", "color": Color(0.7, 0.32, 0.18), "glyph": "IO"},
	"dust_sample": {"name": "Dust sample", "category": "Materials", "color": Color(0.9, 0.68, 0.4), "glyph": "DU"},
	"prism_shard": {"name": "Prism shard", "category": "Rare", "stack": 8, "color": Color(1.0, 0.5, 0.85), "glyph": "PS"},
	"glitter": {"name": "Glitter", "category": "Rare", "stack": 8, "color": Color(1.0, 0.85, 1.0), "glyph": "GL"},
	"ice_core": {"name": "Ice core", "category": "Materials", "color": Color(0.6, 0.85, 1.0), "glyph": "IC"},
	"heater_cell": {"name": "Heater cell", "category": "Materials", "color": Color(1.0, 0.55, 0.25), "glyph": "HC"},
	"aurora_shard": {"name": "Aurora shard", "category": "Rare", "stack": 8, "color": Color(0.3, 1.0, 0.7), "glyph": "AU"},
	# Rare finds (from drones; the lab studies them in a later phase)
	"glow_crystal": {"name": "Glow crystal", "category": "Rare", "stack": 8, "color": Color(0.7, 0.4, 1.0), "glyph": "GC"},
	"ancient_chip": {"name": "Ancient chip", "category": "Rare", "stack": 8, "color": Color(1.0, 0.55, 0.75), "glyph": "AC"},
}


static func is_valid(id: String) -> bool:
	return DEFS.has(id)


static func ids() -> Array:
	return DEFS.keys()


static func def(id: String) -> Dictionary:
	return DEFS.get(id, {})


static func display_name(id: String) -> String:
	return str(def(id).get("name", id))


static func category(id: String) -> String:
	return str(def(id).get("category", ""))


static func stack_max(id: String) -> int:
	return int(def(id).get("stack", DEFAULT_STACK))


static func color(id: String) -> Color:
	return def(id).get("color", Color(0.5, 0.5, 0.5))


## Optional picture for an item: drop art/items/<id>.png (square, transparent background, 256x256 is plenty).
## Returns null when there is none, and the coloured tile with its letters is used instead.
static var _icons: Dictionary = {}
static func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path := "res://art/items/%s.png" % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]


static func glyph(id: String) -> String:
	return str(def(id).get("glyph", "?"))
