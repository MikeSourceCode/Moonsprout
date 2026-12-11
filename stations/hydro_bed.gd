class_name HydroBed
extends Station
## The scientist (botany) plants a seed tray here. It grows in GROW_TIME seconds through three stages
## and is then harvested for moon sprouts (and sometimes the seed tray back). Growth only counts while
## the game runs.

const GROW_TIME := 240.0
const YIELD := 4

var planted := false
var grow_t := 0.0
var _plants: Array[MeshInstance3D] = []
var _dome: MeshInstance3D


func use_skill() -> StringName:
	return &"botany"


func stage() -> int:
	if not planted:
		return 0
	if grow_t >= GROW_TIME:
		return 3
	return 1 if grow_t < GROW_TIME / 3.0 else 2


func is_ready() -> bool:
	return planted and grow_t >= GROW_TIME


func _action_text(_user: Astronaut) -> String:
	match stage():
		0: return "Plant a seed tray"
		3: return "Harvest sprouts"
		_: return "Growing... %d s left" % ceili(GROW_TIME - grow_t)


func _operate(user: Astronaut) -> String:
	if is_ready():
		planted = false
		grow_t = 0.0
		give(user, "sprout", YIELD)
		var bonus := randf() < 0.5
		if bonus:
			give(user, "seed_tray", 1)
		_refresh()
		return "Harvested %d moon sprouts%s" % [YIELD, " and got the seed tray back" if bonus else ""]
	if planted:
		return "Still growing: %d s left" % ceili(GROW_TIME - grow_t)
	if not take(user, "seed_tray", 1):
		return "You need a seed tray"
	planted = true
	grow_t = 0.0
	_refresh()
	return "Planted. Ready in %d minutes" % int(GROW_TIME / 60.0)


func _physics_process(delta: float) -> void:
	if ghost or not planted or grow_t >= GROW_TIME:
		return
	grow_t += delta
	_refresh()


func _refresh() -> void:
	var k := clampf(grow_t / GROW_TIME, 0.0, 1.0) if planted else 0.0
	for p in _plants:
		p.visible = planted
		p.scale = Vector3.ONE * lerpf(0.25, 1.4, k)
		p.position.y = 0.55 + 0.25 * p.scale.y


func save_state() -> Dictionary:
	return {"planted": planted, "grow_t": grow_t}


func load_state(d: Dictionary) -> void:
	planted = bool(d.get("planted", false))
	grow_t = clampf(float(d.get("grow_t", 0.0)), 0.0, GROW_TIME)
	if not planted:
		grow_t = 0.0
	_refresh()


func _build() -> void:
	var steel := Role.mat(Color(0.7, 0.72, 0.78), 0.4, 0.8)
	var soil := Role.mat(Color(0.25, 0.2, 0.17), 0.95)
	var green := Role.mat(Color(0.35, 0.85, 0.3), 0.7)
	var pink := Role.mat(Color(1.0, 0.4, 0.8), 0.3)
	pink.emission_enabled = true
	pink.emission = Color(1.0, 0.4, 0.8)
	Role.box(self, Vector3(2.6, 0.5, 1.3), Vector3(0.0, 0.25, 0.0), steel)               # tray
	Role.box(self, Vector3(2.4, 0.1, 1.1), Vector3(0.0, 0.52, 0.0), soil)
	for i in 3:
		var s := SphereMesh.new()
		s.radius = 0.18
		s.height = 0.5
		_plants.append(Role.mesh_at(self, s, Vector3(-0.8 + 0.8 * i, 0.8, 0.0), green))
	for x in [-1.2, 1.2]:
		Role.cyl(self, 0.03, 1.6, Vector3(x, 1.2, 0.0), steel)                            # posts
	Role.box(self, Vector3(2.6, 0.06, 0.9), Vector3(0.0, 2.0, 0.0), pink)                # grow light
	_solid(Vector3(2.6, 0.5, 1.3), Vector3(0.0, 0.25, 0.0))
	_refresh()
