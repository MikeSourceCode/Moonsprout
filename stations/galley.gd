class_name Galley
extends Station
## The explorer cooks here: 2 moon sprouts + 1 ration pack -> 2 hot meals in COOK_TIME seconds.
## Or, with no sprouts: 1 freeze-dried meal + 1 ration pack -> 2 hot meals (the ship carries plenty).
## Eat a hot meal with H: one heart back and a short speed boost.

const COOK_TIME := 6.0
const IN_SPROUT := 2
const IN_RATION := 1
const OUT_MEALS := 2

var cooking_left := 0.0
var ready_meals := 0
var _steam: MeshInstance3D


func use_skill() -> StringName:
	return &"cook"


func _action_text(_user: Astronaut) -> String:
	if ready_meals > 0:
		return "Take the hot meals (%d)" % ready_meals
	if cooking_left > 0.0:
		return "Cooking... %ds" % ceili(cooking_left)
	if available(_user, "sprout") < IN_SPROUT and available(_user, "freeze_dried_meal") >= 1:
		return "Cook (freeze-dried meal + ration)"
	return "Cook (2 sprouts + 1 ration)"


func _operate(user: Astronaut) -> String:
	if ready_meals > 0:
		var n := ready_meals
		ready_meals = 0
		give(user, "hot_meal", n)
		return "Took %d hot meals" % n
	if cooking_left > 0.0:
		return "Still cooking: %d s" % ceili(cooking_left)
	var no_sprouts := available(user, "sprout") < IN_SPROUT
	if available(user, "ration_pack") < IN_RATION or (no_sprouts and available(user, "freeze_dried_meal") < 1):
		return "Need a freeze-dried meal (or %d moon sprouts) and %d ration pack" % [IN_SPROUT, IN_RATION]
	if no_sprouts:
		take(user, "freeze_dried_meal", 1)
	else:
		take(user, "sprout", IN_SPROUT)
	take(user, "ration_pack", IN_RATION)
	cooking_left = COOK_TIME
	return "Cooking..."


func _physics_process(delta: float) -> void:
	if ghost:
		return
	if cooking_left > 0.0:
		cooking_left -= delta
		if cooking_left <= 0.0:
			cooking_left = 0.0
			ready_meals = OUT_MEALS
			_toast("Meals are ready at the galley")
	if _steam != null:
		_steam.visible = cooking_left > 0.0 or ready_meals > 0
		_steam.position.y = 2.4 + 0.15 * sin(Time.get_ticks_msec() * 0.004)


func save_state() -> Dictionary:
	return {"cooking_left": cooking_left, "ready_meals": ready_meals}


func load_state(d: Dictionary) -> void:
	cooking_left = clampf(float(d.get("cooking_left", 0.0)), 0.0, COOK_TIME)
	ready_meals = clampi(int(d.get("ready_meals", 0)), 0, 99)


func _build() -> void:
	var steel := Role.mat(Color(0.7, 0.72, 0.78), 0.4, 0.8)
	var red := Role.mat(Color(0.85, 0.3, 0.2), 0.6)
	var dark := Role.mat(Color(0.15, 0.17, 0.2), 0.6, 0.4)
	Role.box(self, Vector3(2.4, 1.0, 1.2), Vector3(0.0, 0.5, 0.0), steel)               # counter
	Role.box(self, Vector3(2.5, 0.08, 1.3), Vector3(0.0, 1.04, 0.0), dark)              # top
	Role.cyl(self, 0.35, 0.5, Vector3(-0.6, 1.35, 0.0), red)                            # pot
	Role.cyl(self, 0.3, 0.06, Vector3(0.5, 1.12, 0.0), Role.mat(Color(1.0, 0.5, 0.1), 0.4))   # hot plate
	Role.cyl(self, 0.1, 1.2, Vector3(0.9, 1.7, 0.4), steel)                              # chimney
	Role.box(self, Vector3(2.4, 0.08, 0.5), Vector3(0.0, 1.9, 0.5), red)                 # awning
	var s := SphereMesh.new()
	s.radius = 0.25
	s.height = 0.4
	var white := Role.mat(Color(1, 1, 1, 0.7), 0.9)
	_steam = Role.mesh_at(self, s, Vector3(0.9, 2.4, 0.4), white)
	_steam.visible = false
	_solid(Vector3(2.4, 1.1, 1.2), Vector3(0.0, 0.55, 0.0))
