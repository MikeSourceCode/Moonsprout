class_name HairStyles
extends RefCounted
## Sculpted plastic hair, built from overlapping blobs and bevelled blocks like the moulded hair pieces of a
## toy minifigure. Coordinates are in the model's `upper` space: the head is a cylinder of radius 0.2,
## y 0.62 .. 0.92, facing -Z. Keep the fringe above y 0.85 so the printed brows stay visible.

const STYLES := ["wavy", "bob", "short"]


static func build(style: String, parent: Node3D, mat: Material) -> void:
	match style:
		"wavy":
			_wavy(parent, mat)
		"bob":
			_bob(parent, mat)
		_:
			_short(parent, mat)


# Long wavy hair swept to one side (Yuki): cap, wavy side locks, back mass tapering to the collar.
static func _wavy(p: Node3D, m: Material) -> void:
	_blob(p, m, Vector3(0.0, 0.93, 0.0), Vector3(0.235, 0.14, 0.235))
	# swept fringe: overlapping lumps rising to the right, a parting on the left
	_blob(p, m, Vector3(-0.11, 0.89, -0.165), Vector3(0.085, 0.05, 0.06))
	_blob(p, m, Vector3(0.0, 0.90, -0.175), Vector3(0.09, 0.052, 0.06))
	_blob(p, m, Vector3(0.10, 0.895, -0.165), Vector3(0.09, 0.055, 0.065))
	_blob(p, m, Vector3(0.175, 0.85, -0.10), Vector3(0.05, 0.10, 0.08))
	for side in [-1.0, 1.0]:
		for i in 5:
			var wave := 0.022 if i % 2 == 0 else -0.004
			var x: float = side * (0.19 + wave)
			_blob(p, m, Vector3(x, 0.855 - i * 0.052, 0.02 + i * 0.012), Vector3(0.052, 0.048, 0.095))
	# back mass, waving as it falls
	for i in 7:
		var y := 0.89 - i * 0.04
		var sway := 0.035 * sin(i * 1.9)
		var w := 0.185 - i * 0.004
		_blob(p, m, Vector3(sway, y, 0.165 + 0.01 * i), Vector3(w, 0.05, 0.075))
	_blob(p, m, Vector3(-0.07, 0.62, 0.235), Vector3(0.07, 0.04, 0.05))      # the tips flick out
	_blob(p, m, Vector3(0.08, 0.60, 0.24), Vector3(0.07, 0.04, 0.05))


# Straight bob with a blunt fringe (Lena).
static func _bob(p: Node3D, m: Material) -> void:
	_blob(p, m, Vector3(0.0, 0.93, 0.0), Vector3(0.235, 0.14, 0.235))
	_block(p, m, Vector3(0.44, 0.30, 0.10), Vector3(0.0, 0.77, 0.19))
	for side in [-1.0, 1.0]:
		_block(p, m, Vector3(0.06, 0.26, 0.36), Vector3(side * 0.205, 0.79, 0.03))
		_block(p, m, Vector3(0.07, 0.11, 0.07), Vector3(side * 0.17, 0.865, -0.17))
	_block(p, m, Vector3(0.28, 0.06, 0.06), Vector3(0.0, 0.895, -0.185))


# Short cropped hair with a spiky fringe (Rafael).
static func _short(p: Node3D, m: Material) -> void:
	_blob(p, m, Vector3(0.0, 0.93, 0.0), Vector3(0.232, 0.135, 0.232))
	for i in 5:
		var x := -0.14 + i * 0.07
		var b := _block(p, m, Vector3(0.075, 0.07, 0.075), Vector3(x, 0.895 + 0.01 * (i % 2), -0.185))
		b.rotation_degrees = Vector3(18.0, 0.0, (i - 2) * 9.0)
	for side in [-1.0, 1.0]:
		_block(p, m, Vector3(0.045, 0.13, 0.12), Vector3(side * 0.205, 0.82, -0.02))
	_block(p, m, Vector3(0.38, 0.14, 0.06), Vector3(0.0, 0.84, 0.205))


static func _blob(parent: Node3D, mat: Material, pos: Vector3, radii: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 20
	s.rings = 10
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	mi.scale = radii
	parent.add_child(mi)
	return mi


static func _block(parent: Node3D, mat: Material, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ToyMesh.bevel_box(size, 0.02)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
