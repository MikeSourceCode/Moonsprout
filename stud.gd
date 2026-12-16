class_name Stud
extends Node3D
## A spinning gold coin (a "stud"): fly or walk through it and it is yours. Worth 1 (gold) or 3 (blue, the ones
## up in the air that you need the jetpack for). Every crew member picks them up, not only the lead.
##
##   Stud.spawn(parent, position)             one stud hovering at `position` (a point on or above the ground)
##   Stud.burst(parent, centre, count)        a pop of studs around a spot (defeated drones, fixed beacons)
##   Stud.ring(parent, centre, up, r, n, v)   a circle of studs standing around `centre` (jetpack rings)

const COLLECT_RADIUS := 1.7
const HOVER := 1.0                      # metres above the ground

var value := 1
var pop_delay := 0.0                    # cannot be taken for a moment after a burst
var _home := Vector3.ZERO
var _t := 0.0
var _phase := 0.0
var _basis := Basis.IDENTITY
var _taken := false

static var _mesh_disc: CylinderMesh
static var _mesh_dot: CylinderMesh
static var _mats := {}


static func spawn(parent: Node, pos: Vector3, val := 1, hover := true, pop := 0.0) -> Stud:
	var s := Stud.new()
	s.value = val
	s.name = "Stud"
	s._home = pos + (pos.normalized() * HOVER if hover else Vector3.ZERO)      # before add_child: _ready needs it
	s.pop_delay = pop
	parent.add_child(s)
	return s


static func burst(parent: Node, centre: Vector3, count: int, val := 1) -> void:
	var up := centre.normalized()
	var side := SphereWalker.any_tangent(up)
	for i in count:
		var ang := TAU * float(i) / maxf(count, 1.0) + randf() * 0.5
		var r := 0.8 + 0.5 * float(i % 3)
		Stud.spawn(parent, centre + side.rotated(up, ang) * r + up * 0.2, val, true, 0.35)


## A circle of `n` studs of radius `r` standing upright around `centre`, in the plane of `up` and a tangent.
static func ring(parent: Node, centre: Vector3, up: Vector3, r: float, n: int, val := 3) -> void:
	var side := SphereWalker.any_tangent(up)
	for i in n:
		var ang := TAU * float(i) / float(n)
		var p := centre + (side * cos(ang) + up * sin(ang)) * r
		Stud.spawn(parent, p, val, false)


func _ready() -> void:
	add_to_group("studs")
	_phase = randf() * TAU
	_build()
	var up := _home.normalized()
	var fwd := SphereWalker.any_tangent(up)
	_basis = Basis(up.cross(fwd), up, fwd)
	global_transform = Transform3D(_basis, _home)


static func _material(v: int) -> StandardMaterial3D:
	if not _mats.has(v):
		var m := StandardMaterial3D.new()
		var c := Color(1.0, 0.78, 0.12) if v < 3 else Color(0.35, 0.65, 1.0)
		m.albedo_color = c
		m.metallic = 0.55
		m.roughness = 0.28
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.55
		_mats[v] = m
	return _mats[v]


func _build() -> void:
	if _mesh_disc == null:
		_mesh_disc = CylinderMesh.new()
		_mesh_disc.top_radius = 0.34
		_mesh_disc.bottom_radius = 0.34
		_mesh_disc.height = 0.07
		_mesh_disc.radial_segments = 20
		_mesh_disc.rings = 1
		_mesh_dot = CylinderMesh.new()
		_mesh_dot.top_radius = 0.12
		_mesh_dot.bottom_radius = 0.12
		_mesh_dot.height = 0.05
		_mesh_dot.radial_segments = 12
		_mesh_dot.rings = 1
	var mat := _material(value)
	var holder := Node3D.new()
	holder.rotation_degrees = Vector3(90.0, 0.0, 0.0)          # stand the disc on its edge
	add_child(holder)
	var disc := MeshInstance3D.new()
	disc.mesh = _mesh_disc
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(disc)
	for sgn in [-1.0, 1.0]:
		var dot := MeshInstance3D.new()
		dot.mesh = _mesh_dot
		dot.material_override = mat
		dot.position = Vector3(0.0, sgn * 0.055, 0.0)
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(dot)


func _process(delta: float) -> void:
	if _taken:
		return
	_t += delta
	var up := _home.normalized()
	var lift := sin(_t * 2.2 + _phase) * 0.1
	var pop := 0.0
	if pop_delay > 0.0:
		pop_delay -= delta
		pop = clampf(pop_delay / 0.35, 0.0, 1.0) * 1.0
	global_transform = Transform3D(_basis * Basis(Vector3.UP, _t * 3.2 + _phase), _home + up * (lift + pop))
	if pop_delay > 0.0:
		return
	for a in get_tree().get_nodes_in_group("astronauts"):
		if (a.global_position + a.get_up() * 0.9).distance_to(global_position) < COLLECT_RADIUS:
			_collect(a)
			return


func _collect(by: Node3D) -> void:
	_taken = true
	remove_from_group("studs")
	Profile.add_studs(value)
	Sfx.play("stud", by, global_position, -4.0, 1.0 + 0.1 * float(value > 1), 0.03)
	visible = false
	queue_free()
