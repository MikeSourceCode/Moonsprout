class_name IdleFx
extends Node3D
## Little effects for the idle actions (astronaut.gd, roles/*.gd): floating music notes, a thrown axe that
## sticks in the ground and shrinks away, and a pastel sparkle where invisible butterflies are caught.
##
##   IdleFx.note(world, at, up, colour)             a music note that floats up, sways and fades
##   IdleFx.thrown_axe(world, axe_copy, from, to, up, facing)   the axe flies, sticks, then fades
##   IdleFx.sparkle(world, at, up, colour)          a soft pop of stars

var _kind := "note"
var _t := 0.0
var _life := 1.8
var _up := Vector3.UP
var _origin := Vector3.ZERO
var _sway := 0.0
var _base_scale := 1.0

static var _mats := {}


static func note(world: Node, at: Vector3, up: Vector3, colour: Color) -> IdleFx:
	var n := IdleFx.new()
	n._kind = "note"
	n._up = up
	n._origin = at
	n._sway = randf() * TAU
	world.add_child(n)
	n.global_position = at
	n._build_note(colour)
	return n


func _unlit(c: Color) -> StandardMaterial3D:
	var key := str(c)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		_mats[key] = m
	return _mats[key]


func _build_note(c: Color) -> void:
	add_to_group("idle_fx")
	var m := _unlit(c)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	sm.radial_segments = 10
	sm.rings = 5
	head.mesh = sm
	head.scale = Vector3(1.25, 0.9, 0.35)
	head.rotation_degrees = Vector3(0.0, 0.0, 20.0)
	head.material_override = m
	add_child(head)
	var stem := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.035, 0.34, 0.035)
	stem.mesh = cm
	stem.position = Vector3(0.115, 0.17, 0.0)
	stem.material_override = m
	add_child(stem)
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.14, 0.05, 0.035)
	flag.mesh = fm
	flag.position = Vector3(0.18, 0.3, 0.0)
	flag.rotation_degrees = Vector3(0.0, 0.0, -35.0)
	flag.material_override = m
	add_child(flag)
	for c3 in get_children():
		(c3 as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## `axe` is a copy of the held axe (it keeps its look). It flies from `from` to `to` in an arc, spinning, sticks
## in the ground head first, waits a moment and shrinks away with a little puff.
static func thrown_axe(world: Node, axe: Node3D, from: Vector3, to: Vector3, up: Vector3, facing: Vector3) -> void:
	axe.add_to_group("idle_fx")
	world.add_child(axe)
	axe.global_position = from
	var right := facing.cross(up).normalized()
	var tw := axe.create_tween()
	var fly := 0.32
	tw.tween_method(func(k: float) -> void:
		var p := from.lerp(to + up * 0.55, k) + up * sin(k * PI) * 1.1
		var spin := Basis(right, -k * TAU * 1.5)
		axe.global_transform = Transform3D(spin * Basis(right, up, -facing).orthonormalized(), p), 0.0, 1.0, fly)
	# stuck in the ground: head down, handle up and leaning back toward the thrower
	var lean := Basis(right, deg_to_rad(-28.0))
	var stuck_basis := Basis(right, deg_to_rad(180.0)) * Basis(right, up, -facing).orthonormalized()
	stuck_basis = lean * stuck_basis
	tw.tween_callback(func() -> void:
		axe.global_transform = Transform3D(stuck_basis, to + up * 0.5))
	tw.tween_interval(1.1)
	tw.tween_property(axe, "scale", Vector3.ONE * 0.01, 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		Role.spark_burst(world, to + up * 0.2, up, Color(0.9, 0.95, 1.0))
		axe.queue_free())


static func sparkle(world: Node, at: Vector3, up: Vector3, colour: Color) -> void:
	Role.spark_burst(world, at, up, colour)
	Role.spark_burst(world, at, up, Color(1, 1, 1))


func _process(delta: float) -> void:
	_t += delta
	if _kind != "note":
		return
	var k := _t / _life
	if k >= 1.0:
		queue_free()
		return
	var side := _up.cross(Vector3.FORWARD if absf(_up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	global_position = _origin + _up * (1.5 * k) + side * sin(_t * 3.0 + _sway) * 0.18
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var to_cam := (cam.global_position - global_position)
		to_cam = to_cam - _up * to_cam.dot(_up)
		if to_cam.length_squared() > 0.0001:
			look_at(global_position - to_cam.normalized(), _up)
	var s := (smoothstep(0.0, 0.12, k)) * (1.0 - smoothstep(0.75, 1.0, k))
	scale = Vector3.ONE * maxf(s, 0.01)
