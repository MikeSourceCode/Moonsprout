class_name Floodlight
extends Station
## A tripod floodlight. The engineer feeds it batteries (each one lights it for BURN_TIME seconds).
## Lit floodlights are in group "floodlights"; the dark-side gate (phase 6) looks at them.

const BURN_TIME := 300.0
const MAX_POWER := 900.0
const LIGHT_RANGE := 28.0

var power_left := 0.0
var _lamp_mat: StandardMaterial3D
var _light: SpotLight3D


func use_skill() -> StringName:
	return &"build"


func is_lit() -> bool:
	return power_left > 0.0


func _action_text(_user: Astronaut) -> String:
	return "Add a battery (%d min left)" % ceili(power_left / 60.0) if power_left > 0.0 else "Insert a battery"


func _operate(user: Astronaut) -> String:
	if power_left + BURN_TIME > MAX_POWER:
		return "The floodlight is fully charged"
	if not take(user, "battery", 1):
		return "You need a battery"
	power_left += BURN_TIME
	_refresh()
	return "Floodlight on for %d minutes" % ceili(power_left / 60.0)


## Start it off with `batteries` worth of power (a freshly built one is lit straight away).
func charge(batteries: int) -> void:
	power_left = minf(power_left + BURN_TIME * batteries, MAX_POWER)
	_refresh()


func _physics_process(delta: float) -> void:
	if ghost:
		return
	if power_left > 0.0:
		power_left = maxf(power_left - delta, 0.0)
		if power_left <= 0.0:
			_refresh()
			_toast("A floodlight ran out of power")


func _refresh() -> void:
	var on := power_left > 0.0
	if _light != null:
		_light.visible = on
	if _lamp_mat != null:
		_lamp_mat.emission_enabled = on
		_lamp_mat.albedo_color = Color(1.0, 0.95, 0.7) if on else Color(0.4, 0.4, 0.4)
	if is_inside_tree():
		if on and not is_in_group("floodlights"):
			add_to_group("floodlights")
		elif not on and is_in_group("floodlights"):
			remove_from_group("floodlights")


func save_state() -> Dictionary:
	return {"power_left": power_left}


func load_state(d: Dictionary) -> void:
	power_left = clampf(float(d.get("power_left", 0.0)), 0.0, MAX_POWER)
	_refresh()


func _build() -> void:
	var dark := Role.mat(Color(0.15, 0.17, 0.2), 0.6, 0.4)
	_lamp_mat = Role.mat(Color(0.4, 0.4, 0.4), 0.3)
	_lamp_mat.emission = Color(1.0, 0.9, 0.6)
	_lamp_mat.emission_energy_multiplier = 3.0
	for a in [0.0, 2.1, 4.2]:
		var leg := Vector3(cos(a), 0.0, sin(a)) * 0.5
		Role.cyl(self, 0.03, 1.9, Vector3(leg.x * 0.5, 0.9, leg.z * 0.5), dark, Vector3(leg.z * 20.0, 0.0, -leg.x * 20.0))
	Role.cyl(self, 0.05, 1.4, Vector3(0.0, 2.1, 0.0), dark)
	Role.box(self, Vector3(0.7, 0.45, 0.3), Vector3(0.0, 2.9, -0.1), dark)                   # lamp housing
	Role.box(self, Vector3(0.6, 0.35, 0.05), Vector3(0.0, 2.9, -0.27), _lamp_mat)            # lamp face (front)
	_light = SpotLight3D.new()
	_light.position = Vector3(0.0, 2.9, -0.3)
	_light.rotation_degrees = Vector3(-25.0, 0.0, 0.0)                                         # tilted down, looks along the front
	_light.spot_range = LIGHT_RANGE
	_light.spot_angle = 55.0
	_light.light_energy = 6.0
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	_refresh()
