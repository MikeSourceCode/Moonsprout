class_name Drone
extends SphereWalker
## Unmanned machines that roam the moon.
##   HARVESTER: small, harmless. Collects regolith around its site, runs away from crew that get close.
##              Breaking one drops scrap, sometimes a moon sprout or a rare find.
##   ROVER:     Mars only. A red Mars rover with a small solar panel and an antenna. It keeps its distance and
##              fires a slow, glowing bolt at the nearest astronaut after a flashing warning. Jump over it.
##   GUARD:     bulky, carries a red pennant with a ring of yellow dots (the fictional "Ring" emblem).
##              Patrols, chases the LEAD crew member from a distance, telegraphs (red flash, raised arm)
##              and then slams. A slam costs one heart. Slower than a walking astronaut, so you can run.
## Both are hit by tools (Combat.strike) and ground-pound shockwaves (on_shockwave).

signal died(drone: Drone)

enum Kind { HARVESTER, GUARD, ROVER }
enum State { WORK, ALERT, FLEE, PATROL, CHASE, TELEGRAPH, SLAM, RECOVER }

# ---- tuning
const HARVESTER_HP := 3.0
const GUARD_HP := 8.0
const ROVER_HP := 5.0
const R_PATROL := 1.4
const R_WALK := 3.0
const R_AGGRO := 16.0
const R_KEEP_MIN := 6.0
const R_KEEP_MAX := 11.0
const R_TELEGRAPH := 0.8
const R_COOLDOWN := 2.4
const R_RECOVER := 0.8
const GRAVITY := 6.0
const ACCEL := 12.0
const H_WALK := 1.6
const H_FLEE := 4.2
const H_ALERT_DIST := 7.0
const H_FLEE_DIST := 3.0
const H_FLEE_TIME := 2.5
const G_PATROL := 1.5
const G_CHASE := 4.5
const G_AGGRO := 14.0
const G_LEASH := 22.0
const G_TELEGRAPH_DIST := 2.3
const G_TELEGRAPH_TIME := 0.6
const G_SLAM_REACH := 2.6
const G_RECOVER := 1.0
const SITE_RADIUS := 5.0

var kind := Kind.HARVESTER
var hp := HARVESTER_HP
var home := Vector3.ZERO            # the spot it works around / patrols (world position)
var state := State.WORK
var hit_radius := 0.5
var dead := false

var _vis: Node3D
var _lamp: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _arm: Node3D
var _state_t := 0.0
var _goal := Vector3.ZERO
var _has_goal := false
var _pause := 0.0
var _flash := 0.0
var _threat := Vector3.ZERO
var _ignore := 0.0
var _move_dir := Vector3.ZERO
var _move_speed := 0.0
var _bob := 0.0
var _cooldown := 1.5
var _antenna: Node3D


## Create a drone standing at `at` (any point; it is put on the ground below/above it).
static func spawn(parent: Node, drone_kind: Kind, at: Vector3, hp_left := -1.0) -> Drone:
	var d := Drone.new()
	d.kind = drone_kind
	d.hp = hp_for(drone_kind) if hp_left < 0.0 else hp_left
	d.state = State.WORK if drone_kind == Kind.HARVESTER else State.PATROL
	parent.add_child(d)
	d.global_position = (at - d.moon_center).normalized() * 60.35 + d.moon_center
	d.home = d.global_position
	return d


static func hp_for(k: Kind) -> float:
	match k:
		Kind.GUARD:
			return GUARD_HP
		Kind.ROVER:
			return ROVER_HP
	return HARVESTER_HP


func is_guard() -> bool:
	return kind == Kind.GUARD


func is_rover() -> bool:
	return kind == Kind.ROVER


func is_hostile() -> bool:
	return kind != Kind.HARVESTER


func hit_center() -> Vector3:
	return global_position + get_up() * (0.9 if is_guard() else (0.7 if is_rover() else 0.5))


func _ready() -> void:
	add_to_group("hittable")
	add_to_group("drones")
	add_to_group("shockwave_listeners")
	collision_layer = 1 << 2
	collision_mask = 1 | (1 << 3)
	floor_snap_length = 0.3
	hit_radius = 0.8 if is_guard() else (0.75 if is_rover() else 0.5)
	var shape := SphereShape3D.new()
	shape.radius = 0.75 if is_guard() else (0.6 if is_rover() else 0.45)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = shape.radius
	add_child(col)
	_vis = Node3D.new()
	_vis.top_level = true
	add_child(_vis)
	if is_guard():
		_build_guard()
	elif is_rover():
		_build_rover()
	else:
		_build_harvester()
	heading = any_tangent(get_up())
	_goal = global_position
	_bob = randf() * TAU


# ---------------------------------------------------------------- fighting
func take_hit(damage: float, source: Node = null) -> void:
	if dead or damage <= 0.0:
		return
	hp -= damage
	_flash = 0.15
	var up := get_up()
	var away := Vector3.ZERO
	if source is Node3D:
		_threat = (source as Node3D).global_position
		away = tangent(global_position - _threat, up)
	velocity += away * (4.0 if kind == Kind.HARVESTER else (2.6 if is_rover() else 1.8)) + up * 1.0
	if hp <= 0.0:
		_die()
		return
	if is_hostile():
		if state in [State.PATROL, State.WORK]:
			_set_state(State.CHASE)
	else:
		_set_state(State.FLEE)


func on_shockwave(at: Vector3, radius: float) -> void:
	if not dead and global_position.distance_to(at) <= radius:
		take_hit(2.0, null)
		velocity += get_up() * 2.5


func _die() -> void:
	dead = true
	remove_from_group("hittable")
	remove_from_group("drones")
	remove_from_group("shockwave_listeners")
	var up := get_up()
	Role.spark_burst(get_parent(), hit_center(), up, Color(1.0, 0.7, 0.3))
	Role.spark_burst(get_parent(), hit_center(), up, Color(0.8, 0.9, 1.0))
	var loot := Combat.roll_loot(is_hostile())
	if is_rover():
		loot.append({"id": "iron_ore", "count": randi_range(1, 2)})
	var i := 0
	for stack in loot:
		var ang := TAU * float(i) / maxf(loot.size(), 1.0) + randf()
		var side := tangent(heading, up).rotated(up, ang) * 0.9
		Pickup.spawn(get_parent(), stack["id"], stack["count"], global_position + side + up * 0.1)
		i += 1
	Stud.burst(get_parent(), global_position, 6 if is_hostile() else 4)
	died.emit(self)
	queue_free()


# ---------------------------------------------------------------- brain
func _set_state(s: State) -> void:
	state = s
	_state_t = 0.0
	_has_goal = false
	_pause = 0.0


func _nearest_astronaut() -> Astronaut:
	var best: Astronaut = null
	var bd := 1e9
	for a in get_tree().get_nodes_in_group("astronauts"):
		var d := global_position.distance_to(a.global_position)
		if d < bd:
			bd = d
			best = a
	return best


func _lead() -> Astronaut:
	for a in get_tree().get_nodes_in_group("astronauts"):
		if a.is_lead:
			return a
	return null


func _update_physics(delta: float) -> void:
	if dead:
		return
	var up := get_up()
	_align_to_surface(up)
	_state_t += delta
	_flash = maxf(_flash - delta, 0.0)
	_ignore = maxf(_ignore - delta, 0.0)
	_move_dir = Vector3.ZERO
	_move_speed = 0.0
	if is_guard():
		_think_guard(delta, up)
	elif is_rover():
		_think_rover(delta, up)
	else:
		_think_harvester(delta, up)

	var vert := velocity.dot(up)
	var horiz := velocity - up * vert
	horiz = horiz.move_toward(_move_dir * _move_speed, ACCEL * delta)
	velocity = horiz + up * (vert - GRAVITY * StageDef.gravity_scale() * delta)
	move_and_slide()
	if _move_dir != Vector3.ZERO and _move_speed > 0.1:
		_turn_heading(_move_dir, up, 8.0, delta)
	_update_visual(delta, up, horiz.length())


func _walk_to(point: Vector3, speed: float, up: Vector3) -> float:
	var to := tangent(point - global_position, up)
	var dist := (point - global_position).length()
	_move_dir = to
	_move_speed = speed
	return dist


func _pick_goal(up: Vector3) -> void:
	var ang := randf() * TAU
	var r := randf_range(1.5, SITE_RADIUS)
	var h_up := (home - moon_center).normalized()
	var off := any_tangent(h_up).rotated(h_up, ang) * r
	_goal = (home + off - moon_center).normalized() * 60.35 + moon_center
	_has_goal = true


func _think_harvester(delta: float, up: Vector3) -> void:
	var a := _nearest_astronaut()
	var d := global_position.distance_to(a.global_position) if a != null else 1e9
	match state:
		State.FLEE:
			var from := a.global_position if (a != null and d < 12.0) else _threat
			_move_dir = tangent(global_position - from, up)
			_move_speed = H_FLEE
			if _state_t > H_FLEE_TIME and d > H_FLEE_DIST * 1.5:
				_set_state(State.WORK)
		State.ALERT:
			if a != null:
				_turn_heading(a.global_position - global_position, up, 6.0, delta)
			if d < H_FLEE_DIST:
				_threat = a.global_position
				_set_state(State.FLEE)
			elif d > H_ALERT_DIST * 1.2:
				_set_state(State.WORK)
		_:
			if d < H_FLEE_DIST:
				_threat = a.global_position
				_set_state(State.FLEE)
			elif d < H_ALERT_DIST:
				_set_state(State.ALERT)
			else:
				if _pause > 0.0:
					_pause -= delta                         # "harvesting"
				else:
					if not _has_goal:
						_pick_goal(up)
					if _walk_to(_goal, H_WALK, up) < 0.4:
						_has_goal = false
						_pause = randf_range(1.0, 2.5)
						_move_speed = 0.0


func _think_guard(delta: float, up: Vector3) -> void:
	var lead := _lead()
	var d := global_position.distance_to(lead.global_position) if lead != null else 1e9
	var from_home := global_position.distance_to(home)
	match state:
		State.PATROL, State.WORK:
			if d < G_AGGRO and _ignore <= 0.0 and lead.global_position.distance_to(home) < G_LEASH:
				_set_state(State.CHASE)
				return
			if _pause > 0.0:
				_pause -= delta
				return
			if not _has_goal:
				_pick_goal(up)
			var speed := G_PATROL if from_home < SITE_RADIUS + 2.0 else 3.0
			if _walk_to(_goal if from_home < SITE_RADIUS + 2.0 else home, speed, up) < 0.5:
				_has_goal = false
				_pause = randf_range(0.8, 2.0)
		State.CHASE:
			if lead == null or from_home > G_LEASH or d > G_LEASH:
				_ignore = 4.0                        # gave up: go home, don't turn around at once
				_set_state(State.PATROL)
				return
			if d < G_TELEGRAPH_DIST:
				_set_state(State.TELEGRAPH)
				return
			_walk_to(lead.global_position, G_CHASE, up)
		State.TELEGRAPH:
			if lead != null:
				_turn_heading(lead.global_position - global_position, up, 10.0, delta)
			if _state_t >= G_TELEGRAPH_TIME:
				_slam(lead, up)
				_set_state(State.RECOVER)
		State.RECOVER:
			if _state_t >= G_RECOVER:
				_set_state(State.CHASE)
		_:
			_set_state(State.PATROL)


## The rover keeps its distance (6 to 11 m), circles a little, flashes its lamp and antenna for 0.8 s, then
## fires one slow bolt at the nearest astronaut. It gives up when you are far from its patch.
func _think_rover(delta: float, up: Vector3) -> void:
	var tgt := _nearest_astronaut()
	var d := global_position.distance_to(tgt.global_position) if tgt != null else 1e9
	var from_home := global_position.distance_to(home)
	_cooldown = maxf(_cooldown - delta, 0.0)
	match state:
		State.PATROL, State.WORK:
			if tgt != null and d < R_AGGRO and _ignore <= 0.0 and tgt.global_position.distance_to(home) < G_LEASH:
				_set_state(State.CHASE)
				return
			if _pause > 0.0:
				_pause -= delta
				return
			if not _has_goal:
				_pick_goal(up)
			var speed := R_PATROL if from_home < SITE_RADIUS + 2.0 else 3.0
			if _walk_to(_goal if from_home < SITE_RADIUS + 2.0 else home, speed, up) < 0.5:
				_has_goal = false
				_pause = randf_range(0.8, 2.0)
		State.CHASE:
			if tgt == null or from_home > G_LEASH or d > G_LEASH:
				_ignore = 4.0
				_set_state(State.PATROL)
				return
			_turn_heading(tgt.global_position - global_position, up, 6.0, delta)
			if d > R_KEEP_MAX:
				_walk_to(tgt.global_position, R_WALK, up)
			elif d < R_KEEP_MIN:
				_move_dir = tangent(global_position - tgt.global_position, up)
				_move_speed = R_WALK * 0.8
			else:
				var side := tangent(global_position - tgt.global_position, up).cross(up).normalized()
				_move_dir = side * (1.0 if int(_bob * 0.15) % 2 == 0 else -1.0)
				_move_speed = 1.2
			if _cooldown <= 0.0 and d < R_KEEP_MAX + 3.0:
				_set_state(State.TELEGRAPH)
		State.TELEGRAPH:
			if tgt != null:
				_turn_heading(tgt.global_position - global_position, up, 10.0, delta)
			if _state_t >= R_TELEGRAPH:
				if tgt != null:
					RoverShot.fire(get_parent(), global_position, tgt.global_position, self)
					Sfx.play("claw_launch", self, global_position, -4.0, 1.7, 0.05)
				_cooldown = R_COOLDOWN
				_set_state(State.RECOVER)
		State.RECOVER:
			if _state_t >= R_RECOVER:
				_set_state(State.CHASE)
		_:
			_set_state(State.PATROL)


func _slam(lead: Astronaut, up: Vector3) -> void:
	_puff(0.8)
	if lead != null and global_position.distance_to(lead.global_position) <= G_SLAM_REACH:
		lead.take_damage(1, global_position)


## Guards use the shared dust of the walker base class.
func _puff(strength := 1.0) -> void:
	if _dust == null:
		_dust = _make_dust()
		add_child(_dust)
	super(strength)


# ---------------------------------------------------------------- looks
func _update_visual(delta: float, up: Vector3, speed: float) -> void:
	var fwd := tangent(heading, up)
	if fwd == Vector3.ZERO:
		fwd = any_tangent(up)
	var right := fwd.cross(up).normalized()
	_bob += delta * (4.0 + speed * 2.0)
	var lift := 0.03 * sin(_bob) * (0.4 + speed * 0.3)
	_vis.global_transform = Transform3D(Basis(right, up, -fwd), global_position + up * lift)
	# lamp colour = what it is thinking
	var c := Color(0.3, 1.0, 0.45)
	match state:
		State.ALERT:
			c = Color(1.0, 0.8, 0.2)
		State.FLEE:
			c = Color(1.0, 0.8, 0.2) if int(_state_t * 8.0) % 2 == 0 else Color(0.3, 0.3, 0.1)
		State.CHASE, State.RECOVER:
			c = Color(1.0, 0.25, 0.15)
		State.TELEGRAPH:
			c = Color(1.0, 0.1, 0.05) if int(_state_t * 14.0) % 2 == 0 else Color(1.0, 0.9, 0.9)
		State.PATROL, State.WORK:
			c = Color(1.0, 0.55, 0.1) if is_hostile() else Color(0.3, 1.0, 0.45)
	_lamp_mat.albedo_color = c
	_lamp_mat.emission = c
	_body_mat.emission_enabled = _flash > 0.0
	_body_mat.emission = Color(1.0, 1.0, 1.0)
	if _antenna != null:
		var tgt_rot := 0.0
		if state == State.TELEGRAPH:
			tgt_rot = sin(_state_t * 30.0) * 0.25                   # the antenna buzzes while it aims
		_antenna.rotation.z = lerpf(_antenna.rotation.z, tgt_rot, 1.0 - exp(-20.0 * delta))
	if _arm != null:
		var target := 0.0
		if state == State.TELEGRAPH:
			target = -2.2 * clampf(_state_t / G_TELEGRAPH_TIME, 0.0, 1.0)     # raise
		elif state == State.RECOVER and _state_t < 0.25:
			target = 0.9                                                       # slammed down
		_arm.rotation.x = lerpf(_arm.rotation.x, target, 1.0 - exp(-18.0 * delta))


func _build_harvester() -> void:
	var shell := Role.mat(Color(0.62, 0.7, 0.72), 0.4, 0.6)
	_body_mat = shell
	var dark := Role.mat(Color(0.15, 0.17, 0.2), 0.6, 0.3)
	var s := SphereMesh.new()
	s.radius = 0.34
	s.height = 0.68
	Role.mesh_at(_vis, s, Vector3(0.0, 0.5, 0.0), shell)
	for x in [-0.3, 0.3]:
		Role.cyl(_vis, 0.17, 0.1, Vector3(x, 0.17, 0.0), dark, Vector3(0.0, 0.0, 90.0))      # wheels
	Role.box(_vis, Vector3(0.36, 0.05, 0.3), Vector3(0.0, 0.3, -0.42), dark, Vector3(-18.0, 0.0, 0.0))   # scoop
	Role.cyl(_vis, 0.012, 0.35, Vector3(0.12, 0.95, 0.05), dark)                                  # antenna
	_lamp_mat = Role.mat(Color(0.3, 1.0, 0.45), 0.3)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission_energy_multiplier = 2.0
	var l := SphereMesh.new()
	l.radius = 0.07
	l.height = 0.14
	_lamp = Role.mesh_at(_vis, l, Vector3(0.0, 0.62, -0.31), _lamp_mat)


## A red Mars rover: boxy red body, six wheels, a small solar panel on top, a camera mast with an antenna
## and a stubby cannon in front. Same blocky toy look as the crew.
func _build_rover() -> void:
	var red := Role.mat(Color(0.78, 0.14, 0.1), 0.55, 0.3)
	_body_mat = red
	var dark_red := Role.mat(Color(0.5, 0.08, 0.07), 0.6, 0.3)
	var dark := Role.mat(Color(0.12, 0.12, 0.14), 0.7, 0.2)
	var metal := Role.mat(Color(0.7, 0.72, 0.76), 0.35, 0.8)
	var panel_mat := Role.mat(Color(0.12, 0.2, 0.55), 0.3, 0.5)
	Role.box(_vis, Vector3(0.9, 0.38, 1.25), Vector3(0.0, 0.55, 0.0), red)                      # body
	Role.box(_vis, Vector3(0.7, 0.18, 0.5), Vector3(0.0, 0.8, 0.35), dark_red)                  # rear deck
	for z in [-0.48, 0.0, 0.48]:                                                                 # six wheels
		for x in [-0.55, 0.55]:
			Role.cyl(_vis, 0.2, 0.16, Vector3(x, 0.2, z), dark, Vector3(0.0, 0.0, 90.0))
	for x in [-0.4, 0.4]:
		Role.box(_vis, Vector3(0.08, 0.1, 1.05), Vector3(x, 0.34, 0.0), metal)                   # rocker arms
	# small solar panel on the back, tilted up
	Role.box(_vis, Vector3(0.62, 0.04, 0.42), Vector3(0.0, 1.0, 0.38), panel_mat, Vector3(-12.0, 0.0, 0.0))
	Role.box(_vis, Vector3(0.64, 0.015, 0.02), Vector3(0.0, 1.015, 0.38), metal, Vector3(-12.0, 0.0, 0.0))
	Role.cyl(_vis, 0.03, 0.2, Vector3(0.0, 0.88, 0.4), metal)                                     # panel stalk
	# camera mast and antenna
	Role.cyl(_vis, 0.035, 0.5, Vector3(-0.28, 1.0, -0.3), metal)
	var head := Role.box(_vis, Vector3(0.22, 0.14, 0.14), Vector3(-0.28, 1.3, -0.3), dark)
	_lamp_mat = Role.mat(Color(1.0, 0.55, 0.1), 0.3)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission_energy_multiplier = 2.5
	var eye := SphereMesh.new()
	eye.radius = 0.06
	eye.height = 0.12
	_lamp = Role.mesh_at(_vis, eye, Vector3(-0.28, 1.3, -0.38), _lamp_mat)
	_antenna = Node3D.new()
	_antenna.position = Vector3(0.3, 0.74, 0.2)
	_vis.add_child(_antenna)
	Role.cyl(_antenna, 0.012, 0.8, Vector3(0.0, 0.4, 0.0), metal)
	var tip := SphereMesh.new()
	tip.radius = 0.04
	tip.height = 0.08
	Role.mesh_at(_antenna, tip, Vector3(0.0, 0.82, 0.0), Role.mat(Color(1.0, 0.8, 0.2), 0.4))
	# cannon, pointing forward (-z)
	Role.cyl(_vis, 0.07, 0.4, Vector3(0.0, 0.62, -0.78), dark, Vector3(90.0, 0.0, 0.0))
	Role.box(_vis, Vector3(0.2, 0.16, 0.2), Vector3(0.0, 0.62, -0.58), dark_red)


func _build_guard() -> void:
	var steel := Role.mat(Color(0.28, 0.3, 0.34), 0.45, 0.7)
	_body_mat = steel
	var dark := Role.mat(Color(0.1, 0.1, 0.12), 0.7, 0.2)
	var hazard := Role.mat(Color(0.95, 0.75, 0.1), 0.6)
	Role.box(_vis, Vector3(1.3, 0.85, 1.5), Vector3(0.0, 0.95, 0.0), steel)                 # hull
	Role.box(_vis, Vector3(1.0, 0.3, 1.0), Vector3(0.0, 1.5, 0.1), steel)                   # upper deck
	for x in [-0.78, 0.78]:
		Role.box(_vis, Vector3(0.32, 0.55, 1.7), Vector3(x, 0.32, 0.0), dark)               # treads
	Role.box(_vis, Vector3(1.32, 0.12, 0.2), Vector3(0.0, 0.7, -0.78), hazard)              # hazard stripe
	Role.box(_vis, Vector3(1.32, 0.12, 0.2), Vector3(0.0, 0.7, 0.78), hazard)
	_lamp_mat = Role.mat(Color(1.0, 0.55, 0.1), 0.3)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission_energy_multiplier = 2.5
	var eye := SphereMesh.new()
	eye.radius = 0.15
	eye.height = 0.3
	_lamp = Role.mesh_at(_vis, eye, Vector3(0.0, 1.5, -0.62), _lamp_mat)
	# slam arm (pivot at the shoulder, hangs forward)
	_arm = Node3D.new()
	_arm.position = Vector3(0.55, 1.35, -0.7)
	_vis.add_child(_arm)
	Role.box(_arm, Vector3(0.22, 0.22, 0.9), Vector3(0.0, 0.0, -0.35), dark)
	Role.box(_arm, Vector3(0.4, 0.4, 0.35), Vector3(0.0, 0.0, -0.85), steel)
	# pennant: red with a ring of yellow dots
	Role.cyl(_vis, 0.02, 1.2, Vector3(-0.5, 2.1, 0.55), dark)
	var flag_mat := StandardMaterial3D.new()
	flag_mat.albedo_texture = emblem_texture()
	flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flag_mat.roughness = 0.9
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.48)
	Role.mesh_at(_vis, q, Vector3(-0.5 + 0.38, 2.5, 0.55), flag_mat)


static var _emblem: ImageTexture

## The guards' emblem: a red field with a ring of yellow dots. (An invented design.)
static func emblem_texture() -> ImageTexture:
	if _emblem != null:
		return _emblem
	var img := Image.create(96, 60, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.08, 0.1))
	var cx := 48.0
	var cy := 30.0
	for i in 8:
		var a := TAU * float(i) / 8.0
		var px := cx + cos(a) * 20.0
		var py := cy + sin(a) * 20.0
		for y in 60:
			for x in 96:
				if Vector2(x - px, y - py).length() <= 4.5:
					img.set_pixel(x, y, Color(1.0, 0.85, 0.1))
	_emblem = ImageTexture.create_from_image(img)
	return _emblem
