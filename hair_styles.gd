class_name HairStyles
extends RefCounted
## Sculpted plastic hair, built from overlapping blobs and bevelled blocks like the moulded hair pieces of a
## toy minifigure. Coordinates are in the model's `upper` space: the head is a cylinder of radius 0.2,
## y 0.62 .. 0.92, facing -Z. Keep the fringe above y 0.85 so the printed brows stay visible.

const STYLES := ["wavy", "bob", "short", "pigtails"]


static func build(style: String, parent: Node3D, mat: Material) -> void:
	match style:
		"wavy":
			_wavy(parent, mat)
		"bob":
			_bob(parent, mat)
		"pigtails":
			_pigtails(parent, mat)
		_:
			_short(parent, mat)


# Long wavy hair swept to one side (Vicka): cap, wavy side locks, back mass tapering to the collar.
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


# Chin-length bob (Lena): a rounded helmet of hair that curls under at the ends, with a blunt, slightly curved
# fringe. Everything is made of overlapping blobs so the outline is smooth, not blocky.
static func _bob(p: Node3D, m: Material) -> void:
	_blob(p, m, Vector3(0.0, 0.93, 0.0), Vector3(0.24, 0.145, 0.24))                    # crown
	_blob(p, m, Vector3(0.0, 0.79, 0.085), Vector3(0.235, 0.20, 0.175))                 # back mass
	for side in [-1.0, 1.0]:
		_blob(p, m, Vector3(side * 0.197, 0.77, 0.0), Vector3(0.058, 0.175, 0.165))     # side curtains
		_blob(p, m, Vector3(side * 0.17, 0.635, 0.035), Vector3(0.075, 0.05, 0.14))      # ends curl under
		_blob(p, m, Vector3(side * 0.10, 0.625, 0.165), Vector3(0.085, 0.048, 0.07))     # back corners tuck in
	_blob(p, m, Vector3(0.0, 0.625, 0.19), Vector3(0.14, 0.048, 0.06))                    # nape line
	# curved blunt fringe: five lumps following the forehead
	for i in 5:
		var x := -0.14 + i * 0.07
		var z := -0.188 + 0.045 * pow(x / 0.14, 2.0)
		_blob(p, m, Vector3(x, 0.893, z), Vector3(0.062, 0.046, 0.05))
	_blob(p, m, Vector3(-0.185, 0.865, -0.1), Vector3(0.04, 0.07, 0.07))                  # sideburn locks frame the face
	_blob(p, m, Vector3(0.185, 0.865, -0.1), Vector3(0.04, 0.07, 0.07))


# Two high pigtails (Vicka): bangs across the forehead, two tails tied at the sides of the head with yellow bands,
# each tapering and flicking out at the tip.
static func _pigtails(p: Node3D, m: Material) -> void:
	_blob(p, m, Vector3(0.0, 0.93, 0.0), Vector3(0.24, 0.145, 0.24))                    # crown
	_blob(p, m, Vector3(0.0, 0.84, 0.10), Vector3(0.20, 0.13, 0.13))                    # back of the head
	# side-swept bangs
	_blob(p, m, Vector3(-0.11, 0.893, -0.17), Vector3(0.075, 0.05, 0.055))
	_blob(p, m, Vector3(0.0, 0.90, -0.178), Vector3(0.085, 0.052, 0.055))
	_blob(p, m, Vector3(0.11, 0.893, -0.17), Vector3(0.075, 0.05, 0.055))
	_blob(p, m, Vector3(-0.185, 0.87, -0.09), Vector3(0.04, 0.07, 0.07))
	_blob(p, m, Vector3(0.185, 0.87, -0.09), Vector3(0.04, 0.07, 0.07))
	var tie := StandardMaterial3D.new()
	tie.albedo_color = Color(1.0, 0.82, 0.15)
	tie.roughness = 0.35
	for side in [-1.0, 1.0]:
		var root := Vector3(side * 0.225, 0.83, 0.075)
		_blob(p, m, root + Vector3(side * -0.02, 0.0, 0.0), Vector3(0.05, 0.06, 0.06))   # gathered base
		_blob(p, tie, root + Vector3(side * 0.035, -0.03, 0.01), Vector3(0.038, 0.038, 0.038))   # hair band
		for i in 11:
			var t := float(i) / 10.0
			var x: float = side * (0.285 + 0.07 * t + 0.03 * sin(t * PI))
			var y := 0.775 - 0.0425 * float(i) + 0.02 * t * t
			var r := 0.062 - 0.026 * t
			_blob(p, m, Vector3(x, y, 0.085 + 0.006 * float(i)), Vector3(r, 0.045 - 0.012 * t, r))
		_blob(p, m, Vector3(side * 0.375, 0.29 + 0.35, 0.16), Vector3(0.028, 0.034, 0.028))   # the flicked tip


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
	_blob(p, m, Vector3(0.03, 0.975, -0.08), Vector3(0.12, 0.05, 0.15))                   # a small quiff on top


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
