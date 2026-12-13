class_name ClawTool
extends Node3D
## A claw-machine hand on a telescoping arm. Built along +Y like every tool (the arm rotates it forward).
## fire(user): the arm extends up to REACH metres along the user's facing, the three prongs open,
## the claw closes on whatever is at the head (a loose item or a drone), and the arm reels it back in.
##   - item: reeled to the user and added to their bag
##   - harvester drone: damaged and dragged to the user (it then runs off)
##   - guard drone: too heavy to drag, takes a pinch of damage
## Keep the numbers here; they are the feel.

enum Phase { IDLE, EXTEND, CLOSE, RETRACT }

const REACH := 4.5
const EXTEND_SPEED := 14.0         # m/s
const RETRACT_SPEED := 9.0
const CLOSE_TIME := 0.18
const GRAB_RADIUS := 1.0           # around the head, along the ground
const ASSIST_RADIUS := 1.6         # the same, once the claw has locked a target (aim assist)
const ASSIST_RANGE := REACH + 1.5  # how far away a target can be and still be picked
const ASSIST_CONE := 0.6           # radians either side of the facing (about 34 degrees)
const ASSIST_TURN := 6.0           # rad/s the arm may swing toward a moving target in flight
const HOME_LEN := 0.35             # length of the folded arm

var phase := Phase.IDLE
var length := HOME_LEN
var open := 0.0                    # 0 closed .. 1 open

var _cable: MeshInstance3D
var _head: Node3D
var _prongs: Array[Node3D] = []
var _user: Astronaut
var _dir := Vector3.FORWARD
var _grabbed: Node3D
var _locked: Node3D                # the target the aim assist chose on firing
var _t := 0.0


## Build the meshes; returns the tip node (where the claw head sits when folded).
func build() -> Node3D:
	var dark := Role.mat(Color(0.2, 0.21, 0.24), 0.5, 0.5)
	var green := Role.mat(Color(0.2, 0.75, 0.35), 0.5, 0.3)
	var steel := Role.mat(Color(0.8, 0.82, 0.86), 0.35, 0.9)
	Role.cyl(self, 0.035, 0.22, Vector3.ZERO, dark)                           # handle
	Role.cyl(self, 0.06, 0.3, Vector3(0.0, 0.26, 0.0), green)                  # housing
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.02
	cm.height = 1.0
	cm.radial_segments = 6
	cm.rings = 1
	_cable = Role.mesh_at(self, cm, Vector3(0.0, 0.41, 0.0), steel)
	_head = Node3D.new()
	add_child(_head)
	Role.cyl(_head, 0.045, 0.06, Vector3.ZERO, dark)                           # hub
	for i in 3:
		var pivot := Node3D.new()
		pivot.rotation.y = TAU * float(i) / 3.0
		_head.add_child(pivot)
		var arm := Node3D.new()                 # swings out from the hub
		arm.position = Vector3(0.035, 0.0, 0.0)
		pivot.add_child(arm)
		Role.box(arm, Vector3(0.02, 0.2, 0.03), Vector3(0.0, 0.1, 0.0), steel)  # prong (hangs along +Y: the open end)
		Role.box(arm, Vector3(0.05, 0.03, 0.03), Vector3(-0.012, 0.2, 0.0), steel)   # tip hook
		_prongs.append(arm)
	var tip := Node3D.new()
	tip.name = "claw_tip"
	add_child(tip)
	_apply()
	return tip


func is_busy() -> bool:
	return phase != Phase.IDLE


## Shoot the claw. Ignored while it is already out.
func fire(user: Astronaut) -> void:
	if phase != Phase.IDLE or user == null:
		return
	_user = user
	var up := user.get_up()
	_dir = SphereWalker.tangent(user.heading, up)
	if _dir == Vector3.ZERO:
		_dir = SphereWalker.any_tangent(up)
	_grabbed = null
	_locked = pick_assist_target(user, _dir) if GameSettings.aim_assist else null
	if _locked != null:
		_dir = _aim_at(_locked, user, _dir)
		user.heading = _dir                  # the whole astronaut turns to the target, so the arm visibly points at it
	phase = Phase.EXTEND
	user.model.set_holding(true, 0.17)
	Sfx.play("claw_launch", user, _head.global_position, -2.0)


## World position of the claw head.
func head_position() -> Vector3:
	return _head.global_position


func _physics_process(delta: float) -> void:
	match phase:
		Phase.EXTEND:
			length = minf(length + EXTEND_SPEED * delta, REACH)
			open = minf(open + delta * 8.0, 1.0)
			_steer(delta)
			_apply()
			var target := _find_target()
			if target != null or length >= REACH:
				_grabbed = target
				phase = Phase.CLOSE
				_t = 0.0
		Phase.CLOSE:
			_t += delta
			open = maxf(1.0 - _t / CLOSE_TIME, 0.0)
			_apply()
			if _t >= CLOSE_TIME:
				_on_grab()
				phase = Phase.RETRACT
				if _user != null:
					Sfx.play("claw_grab", _user, _head.global_position, -1.0)
					Sfx.play("claw_retract", _user, _head.global_position, -4.0)
		Phase.RETRACT:
			length = maxf(length - RETRACT_SPEED * delta, HOME_LEN)
			_apply()
			_drag_target()
			if length <= HOME_LEN + 0.001:
				_deliver()
				phase = Phase.IDLE
				if _user != null:
					_user.model.set_holding(false)


## Aim assist: the best thing in front of the user. Scored by how far off the facing it is and how far away
## it is, so the closest thing near the crosshair wins. Loose items count, and so do drones.
static func pick_assist_target(user: Astronaut, facing: Vector3) -> Node3D:
	var up := user.get_up()
	var best: Node3D = null
	var best_score := INF
	var cands: Array = []
	cands.append_array(user.get_tree().get_nodes_in_group("pickups"))
	cands.append_array(user.get_tree().get_nodes_in_group("hittable"))
	for c in cands:
		if not (c is Node3D) or not is_instance_valid(c) or c == user or c.is_queued_for_deletion():
			continue
		var to: Vector3 = (c as Node3D).global_position - user.global_position
		if absf(to.dot(up)) > 2.5:
			continue
		var flat := to - up * to.dot(up)
		var dist := flat.length()
		if dist < 0.3 or dist > ASSIST_RANGE:
			continue
		var ang := facing.angle_to(flat)
		if ang > ASSIST_CONE:
			continue
		var score := ang * 3.0 + dist * 0.25
		if score < best_score:
			best_score = score
			best = c
	return best


## Flat direction from the user to a node, along the surface.
static func _aim_at(node: Node3D, user: Astronaut, fallback: Vector3) -> Vector3:
	var up := user.get_up()
	var to := node.global_position - user.global_position
	var flat := to - up * to.dot(up)
	return flat.normalized() if flat.length() > 0.05 else fallback


## While the claw is out, swing it toward a locked target that moves (a drone dodging about).
func _steer(delta: float) -> void:
	if _locked == null or not is_instance_valid(_locked) or _locked.is_queued_for_deletion() or _user == null:
		_locked = null
		return
	var want := _aim_at(_locked, _user, _dir)
	var ang := _dir.angle_to(want)
	if ang < 0.0001:
		return
	var axis := _dir.cross(want)
	if axis.length() < 0.0001:
		return
	_dir = _dir.rotated(axis.normalized(), minf(ang, ASSIST_TURN * delta)).normalized()
	_user.heading = _dir


## Cable length and claw opening onto the meshes.
func _apply() -> void:
	_cable.scale = Vector3(1.0, length, 1.0)
	_cable.position.y = 0.41 + length * 0.5
	_head.position.y = 0.41 + length
	for p in _prongs:
		p.rotation.z = -0.2 - open * 0.7        # prongs splay outward as the claw opens


## What is near the claw head (a point out along the facing), ignoring height differences up to ~2 m.
func _find_target() -> Node3D:
	if _user == null:
		return null
	var up := _user.get_up()
	var spot := _user.global_position + _dir * length
	var best: Node3D = null
	var bd := ASSIST_RADIUS if _locked != null else GRAB_RADIUS
	for p in get_tree().get_nodes_in_group("pickups"):
		var d := _flat_dist(p.global_position, spot, up)
		if d < bd and absf((p.global_position - spot).dot(up)) < 2.0:
			bd = d
			best = p
	for h in get_tree().get_nodes_in_group("hittable"):
		var d2 := _flat_dist(h.global_position, spot, up) - float(h.hit_radius) * 0.5
		if d2 < bd and absf((h.global_position - spot).dot(up)) < 2.0:
			bd = d2
			best = h
	return best


static func _flat_dist(a: Vector3, b: Vector3, up: Vector3) -> float:
	var d := a - b
	return (d - up * d.dot(up)).length()


func _on_grab() -> void:
	if _grabbed == null or not is_instance_valid(_grabbed):
		_grabbed = null
		return
	if _grabbed.has_method("take_hit"):
		var big: bool = _grabbed.has_method("is_guard") and _grabbed.is_guard()
		_grabbed.take_hit(0.5 if big else 1.0, _user)
		if big or (_grabbed.get("dead") == true) or _grabbed.is_queued_for_deletion():
			_grabbed = null          # too heavy to drag, or already broken


func _drag_target() -> void:
	if _grabbed == null or not is_instance_valid(_grabbed):
		_grabbed = null
		return
	var pos := _head.global_position
	if _grabbed.has_method("take_hit"):
		_grabbed.velocity = Vector3.ZERO
	_grabbed.global_position = pos - _user.get_up() * (0.2 if _grabbed is Pickup else 0.9)


func _deliver() -> void:
	if _grabbed != null and is_instance_valid(_grabbed) and _user != null:
		if _grabbed is Pickup:
			(_grabbed as Pickup).collect_by(_user)
	_grabbed = null
