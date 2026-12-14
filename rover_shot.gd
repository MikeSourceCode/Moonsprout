class_name RoverShot
extends Node3D
## A slow glowing bolt from a red rover. It skims the ground about chest height, so a jump clears it.
## One heart of damage and a knock-back, like a guard's slam. Fades after a few seconds.

const SPEED := 7.0
const LIFE := 3.5
const HIT_RADIUS := 0.65
const HEIGHT := 0.85
const R := 60.35

var dir := Vector3.FORWARD          # unit vector along the ground
var shooter: Node = null
var _age := 0.0
var _spent := false

static func fire(parent: Node, from: Vector3, toward: Vector3, who: Node = null) -> RoverShot:
	var s := RoverShot.new()
	s.shooter = who
	parent.add_child(s)
	var up := from.normalized()
	s.global_position = from + up * HEIGHT
	var flat := toward - from
	flat -= up * flat.dot(up)
	s.dir = flat.normalized() if flat.length() > 0.01 else SphereWalker.any_tangent(up)
	return s


func _ready() -> void:
	add_to_group("rover_shots")
	var m := SphereMesh.new()
	m.radius = 0.2
	m.height = 0.4
	m.radial_segments = 10
	m.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.45, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.35, 0.1)
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.45, 0.2)
	l.light_energy = 1.5
	l.omni_range = 4.0
	add_child(l)


func _physics_process(delta: float) -> void:
	if _spent:
		return
	_age += delta
	if _age >= LIFE:
		_burst(false)
		return
	var up := global_position.normalized()
	global_position = (global_position + dir * SPEED * delta).normalized() * (R + HEIGHT)
	var nup := global_position.normalized()
	dir = (dir - nup * dir.dot(nup)).normalized()                 # stay along the ground as it curves
	scale = Vector3.ONE * (1.0 + 0.15 * sin(_age * 20.0))
	for a in get_tree().get_nodes_in_group("astronauts"):
		var centre: Vector3 = a.global_position + a.get_up() * 0.8
		if centre.distance_to(global_position) <= HIT_RADIUS:
			a.take_damage(1, global_position - dir * 0.5)
			_burst(true)
			return
	for st in get_tree().get_nodes_in_group("stations"):
		if st is Node3D and st.global_position.distance_to(global_position) < 0.8:
			_burst(false)
			return


func _burst(hit: bool) -> void:
	_spent = true
	Role.spark_burst(get_parent(), global_position, global_position.normalized(), Color(1.0, 0.5, 0.2))
	if hit:
		Role.spark_burst(get_parent(), global_position, global_position.normalized(), Color(1.0, 0.9, 0.6))
	queue_free()
