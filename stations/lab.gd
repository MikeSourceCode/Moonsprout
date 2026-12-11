class_name Lab
extends Station
## The scientist studies rare finds here. The first finding unlocks the Floodlight blueprint, later ones
## give data points (used by missions). Takes RESEARCH_TIME seconds per find.

const RESEARCH_TIME := 8.0
const RARE := ["glow_crystal", "ancient_chip"]

var research_left := 0.0
var _screen_mat: StandardMaterial3D


func use_skill() -> StringName:
	return &"lab"


func _action_text(_user: Astronaut) -> String:
	return "Researching... %ds" % ceili(research_left) if research_left > 0.0 else "Research a rare find"


func _operate(user: Astronaut) -> String:
	if research_left > 0.0:
		return "The lab is busy: %d s left" % ceili(research_left)
	for id in RARE:
		if take(user, id, 1):
			research_left = RESEARCH_TIME
			return "Researching the %s..." % Items.display_name(id).to_lower()
	return "Nothing to study. Drones sometimes carry rare finds."


func _physics_process(delta: float) -> void:
	if ghost or research_left <= 0.0:
		_pulse(0.0)
		return
	research_left -= delta
	_pulse(1.0)
	if research_left <= 0.0:
		research_left = 0.0
		var w := _world()
		if w == null:
			return
		if not w.is_unlocked("floodlight"):
			w.unlock("floodlight")
			_toast("Research complete: Floodlight blueprint unlocked (build mode, B)")
		else:
			w.research_points += 1
			_toast("Research complete: +1 data point (%d)" % w.research_points)


func _pulse(on: float) -> void:
	if _screen_mat != null:
		_screen_mat.emission_energy_multiplier = lerpf(0.6, 2.5, on * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01)))


func save_state() -> Dictionary:
	return {"research_left": research_left}


func load_state(d: Dictionary) -> void:
	research_left = clampf(float(d.get("research_left", 0.0)), 0.0, RESEARCH_TIME)


func _build() -> void:
	var white := Role.mat(Color(0.9, 0.92, 0.95), 0.5, 0.2)
	var dark := Role.mat(Color(0.15, 0.17, 0.2), 0.6, 0.4)
	_screen_mat = Role.mat(Color(0.2, 0.8, 1.0), 0.3)
	_screen_mat.emission_enabled = true
	_screen_mat.emission = Color(0.2, 0.8, 1.0)
	Role.box(self, Vector3(3.0, 1.7, 2.2), Vector3(0.0, 0.85, 0.0), white)             # module
	Role.box(self, Vector3(2.6, 0.5, 0.06), Vector3(0.0, 1.1, -1.12), _screen_mat)      # window strip (front)
	Role.box(self, Vector3(0.6, 1.2, 0.08), Vector3(-1.0, 0.6, -1.12), dark)            # door
	Role.cyl(self, 0.05, 0.9, Vector3(0.9, 2.15, 0.3), dark)                            # mast
	var dish := SphereMesh.new()
	dish.radius = 0.4
	dish.height = 0.4
	Role.mesh_at(self, dish, Vector3(0.9, 2.65, 0.3), white, Vector3(-30.0, 0.0, 0.0))
	Role.box(self, Vector3(0.9, 0.08, 0.5), Vector3(0.0, 0.5, -1.55), dark)             # table outside
	Role.cyl(self, 0.08, 0.2, Vector3(0.2, 0.7, -1.55), Role.mat(Color(0.5, 1.0, 0.7, 1.0), 0.2))   # flask
	_solid(Vector3(3.0, 1.7, 2.2), Vector3(0.0, 0.85, 0.0))
