class_name StageDef
extends RefCounted
## The planets (stages). One table describes everything that differs between them: ground colours and
## relief, sky, light, fog, things hanging in the sky, scattered scenery and gravity. Stage.apply() (stage.gd)
## turns an entry into a world; main.gd asks here which one to build.
##
## To add a planet: add an id to ORDER and an entry to DEFS (copy one and change the numbers).
## Pick one when starting: `--stage=mars` (or MOONSPROUT_STAGE=mars). The take-off card moves on to the next.

const ORDER := ["moon", "mars", "fantasy", "ice"]

## The stage being played. Set before the main scene loads (the card, a load, the command line).
static var current := ""

const DEFS := {
	"moon": {
		"name": "The Moon",
		"tagline": "Grey dust, long shadows, Earth overhead.",
		"gravity_scale": 1.0,
		"earth": true,                       # the textured Earth hangs in the sky
		"stars": true,
		"soil_light": Color(0.60, 0.59, 0.56), "soil_dark": Color(0.34, 0.33, 0.32),
		"crater_strength": 1.0, "grain_strength": 1.0, "pebble_strength": 1.0,
		"rugged": 0.0, "ripple": 0.0, "sparkle": 0.0, "ice": 0.0,
		"sun_color": Color(1.0, 1.0, 1.0), "sun_energy": 1.0,
		"ambient_color": Color(0.10, 0.10, 0.12), "ambient_energy": 0.6,
		"fill_color": Color(0.72, 0.82, 1.0), "fill_energy": 0.45,
		"sky": {},                           # empty = plain black space
		"fog": {},
		"bodies": [],
		"scenery": {},
	},
	"mars": {
		"name": "Mars",
		"tagline": "Rust-red sand, rugged ridges and a dusty orange-yellow sky.",
		"gravity_scale": 1.25,
		"earth": false,
		"stars": false,
		"soil_light": Color(0.80, 0.40, 0.20), "soil_dark": Color(0.56, 0.26, 0.14),
		"crater_strength": 0.10, "grain_strength": 1.3, "pebble_strength": 0.9,
		"rugged": 1.0, "ripple": 0.35, "sparkle": 0.0, "ice": 0.0,
		"sun_color": Color(1.0, 0.84, 0.64), "sun_energy": 1.05,
		"ambient_color": Color(0.46, 0.27, 0.15), "ambient_energy": 0.85,
		"fill_color": Color(1.0, 0.62, 0.38), "fill_energy": 0.30,
		"sky": {
			"horizon": Color(1.00, 0.78, 0.40), "zenith": Color(0.80, 0.42, 0.18), "haze": Color(1.0, 0.66, 0.30),
			"sun_glow": Color(1.0, 0.90, 0.60), "dust": 1.0, "sparkle": 0.0, "stars": 0.0, "aurora": 0.0,
		},
		"fog": {"color": Color(0.95, 0.62, 0.32), "density": 0.0065},
		"bodies": [
			{"dir": Vector3(-0.55, 0.60, -0.55), "dist": 300.0, "radius": 5.0, "color": Color(0.45, 0.38, 0.33), "glow": 0.05},
			{"dir": Vector3(0.50, 0.75, 0.40), "dist": 320.0, "radius": 2.8, "color": Color(0.52, 0.45, 0.40), "glow": 0.05},
		],
		"scenery": {"kind": "rocks", "count": 280, "big": 40},
	},
	"fantasy": {
		"name": "Amethyst",
		"tagline": "Purple sand and pebbles under a pink, sparkling sky.",
		"gravity_scale": 0.8,
		"earth": false,
		"stars": false,
		"soil_light": Color(0.62, 0.36, 0.74), "soil_dark": Color(0.34, 0.18, 0.50),
		"crater_strength": 0.18, "grain_strength": 1.2, "pebble_strength": 2.2,
		"rugged": 0.35, "ripple": 1.0, "sparkle": 1.0, "ice": 0.0,
		"sun_color": Color(1.0, 0.82, 0.96), "sun_energy": 1.0,
		"ambient_color": Color(0.50, 0.28, 0.55), "ambient_energy": 0.9,
		"fill_color": Color(1.0, 0.55, 0.85), "fill_energy": 0.35,
		"sky": {
			"horizon": Color(1.00, 0.62, 0.84), "zenith": Color(0.78, 0.34, 0.74), "haze": Color(1.0, 0.72, 0.9),
			"sun_glow": Color(1.0, 0.85, 0.95), "dust": 0.0, "sparkle": 1.0, "stars": 0.0, "aurora": 0.0,
		},
		"fog": {"color": Color(0.95, 0.55, 0.80), "density": 0.0045},
		"bodies": [
			{"dir": Vector3(-0.6, 0.45, -0.65), "dist": 420.0, "radius": 70.0, "color": Color(0.82, 0.55, 0.95), "glow": 0.25, "ring": true},
		],
		"scenery": {"kind": "crystals", "count": 230, "big": 55},
	},
	"ice": {
		"name": "Glacier",
		"tagline": "Blue ice under a dark sky, with a slow aurora.",
		"gravity_scale": 1.0,
		"earth": false,
		"stars": true,
		"soil_light": Color(0.62, 0.82, 0.97), "soil_dark": Color(0.28, 0.48, 0.78),
		"crater_strength": 0.12, "grain_strength": 0.5, "pebble_strength": 0.6,
		"rugged": 0.55, "ripple": 0.0, "sparkle": 0.6, "ice": 1.0,
		"sun_color": Color(0.82, 0.92, 1.0), "sun_energy": 0.95,
		"ambient_color": Color(0.12, 0.20, 0.36), "ambient_energy": 0.9,
		"fill_color": Color(0.45, 0.85, 0.85), "fill_energy": 0.35,
		"sky": {
			"horizon": Color(0.05, 0.10, 0.20), "zenith": Color(0.01, 0.02, 0.06), "haze": Color(0.10, 0.22, 0.36),
			"sun_glow": Color(0.7, 0.85, 1.0), "dust": 0.0, "sparkle": 0.0, "stars": 1.0, "aurora": 1.0,
			"aurora_a": Color(0.15, 1.0, 0.55), "aurora_b": Color(0.55, 0.25, 1.0),
		},
		"fog": {"color": Color(0.35, 0.55, 0.80), "density": 0.003},
		"bodies": [
			{"dir": Vector3(0.7, 0.35, -0.6), "dist": 340.0, "radius": 55.0, "color": Color(0.55, 0.70, 0.90), "glow": 0.12},
		],
		"scenery": {"kind": "ice", "count": 230, "big": 50},
	},
}


## The id of the stage to play: --stage=ID or MOONSPROUT_STAGE the first time, then whatever was set.
static func current_id() -> String:
	if current == "":
		current = "moon"
		var env := OS.get_environment("MOONSPROUT_STAGE")
		if env != "":
			current = env
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--stage="):
				current = arg.substr(8)
	if not DEFS.has(current):
		current = "moon"
	return current


static func get_def(id: String) -> Dictionary:
	return DEFS[id] if DEFS.has(id) else DEFS["moon"]


static func current_def() -> Dictionary:
	return get_def(current_id())


## The stage after `id`, or "" after the last one.
static func next_id(id: String) -> String:
	var i := ORDER.find(id)
	if i == -1 or i + 1 >= ORDER.size():
		return ""
	return ORDER[i + 1]


static func gravity_scale() -> float:
	return float(current_def().get("gravity_scale", 1.0))
