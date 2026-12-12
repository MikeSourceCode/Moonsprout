class_name ToyMesh
extends RefCounted
## Small mesh builders for the plastic-toy look: a box with chamfered edges (so highlights run along the
## edges like moulded plastic) and a curved strip that follows the front of the round head (for the printed face).

static var _cache: Dictionary = {}


## A box whose 12 edges and 8 corners are chamfered by `bevel` metres. Flat-shaded faces.
static func bevel_box(size: Vector3, bevel := 0.02) -> ArrayMesh:
	var key := "%s|%s" % [size, bevel]
	if _cache.has(key):
		return _cache[key]
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.8)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array[Vector3] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				corners.append(Vector3(sx, sy, sz))

	# Vertex of corner `s` that belongs to the face on axis `a`.
	var fv := func(s: Vector3, a: int) -> Vector3:
		var v := Vector3.ZERO
		for i in 3:
			v[i] = s[i] * (h[i] if i == a else h[i] - b)
		return v
	var tri := func(p0: Vector3, p1: Vector3, p2: Vector3, outward: Vector3) -> void:
		# Godot treats clockwise triangles (seen from outside) as front faces.
		var n := (p1 - p0).cross(p2 - p0)
		var out_n := n.normalized()
		if n.dot(outward) > 0.0:
			var t := p1
			p1 = p2
			p2 = t
		else:
			out_n = -out_n
		st.set_normal(out_n)
		st.add_vertex(p0)
		st.add_vertex(p1)
		st.add_vertex(p2)
	var quad := func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, outward: Vector3) -> void:
		tri.call(p0, p1, p2, outward)
		tri.call(p0, p2, p3, outward)

	# 6 faces
	for a in 3:
		var i := (a + 1) % 3
		var j := (a + 2) % 3
		for sa in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[a] = sa
			var pts: Array[Vector3] = []
			for ij in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var s := Vector3.ZERO
				s[a] = sa
				s[i] = ij[0]
				s[j] = ij[1]
				pts.append(fv.call(s, a))
			quad.call(pts[0], pts[1], pts[2], pts[3], out)
	# 12 edge strips
	for a in 3:
		for c in range(a + 1, 3):
			var e := 3 - a - c
			for sa in [-1.0, 1.0]:
				for sc in [-1.0, 1.0]:
					var s1 := Vector3.ZERO
					s1[a] = sa
					s1[c] = sc
					s1[e] = 1.0
					var s2 := s1
					s2[e] = -1.0
					var out := Vector3.ZERO
					out[a] = sa
					out[c] = sc
					quad.call(fv.call(s1, a), fv.call(s2, a), fv.call(s2, c), fv.call(s1, c), out)
	# 8 corners
	for s in corners:
		tri.call(fv.call(s, 0), fv.call(s, 1), fv.call(s, 2), s)
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## A strip hugging a vertical cylinder of radius `r` on its -Z side (the front), `span_deg` either side
## of the centre and `half_h` up and down. UV 0..1; u runs left to right as seen from the front.
static func curved_strip(r: float, half_h: float, span_deg: float, steps := 14) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span := deg_to_rad(span_deg)
	for i in steps:
		var t0 := -span + 2.0 * span * float(i) / steps
		var t1 := -span + 2.0 * span * float(i + 1) / steps
		var u0 := 1.0 - float(i) / steps
		var u1 := 1.0 - float(i + 1) / steps
		var pts := [
			[Vector3(r * sin(t0), -half_h, -r * cos(t0)), Vector2(u0, 1.0), t0],
			[Vector3(r * sin(t1), -half_h, -r * cos(t1)), Vector2(u1, 1.0), t1],
			[Vector3(r * sin(t1), half_h, -r * cos(t1)), Vector2(u1, 0.0), t1],
			[Vector3(r * sin(t0), half_h, -r * cos(t0)), Vector2(u0, 0.0), t0],
		]
		for k in [0, 1, 2, 0, 2, 3]:
			var p: Array = pts[k]
			st.set_normal(Vector3(sin(p[2]), 0.0, -cos(p[2])))
			st.set_uv(p[1])
			st.add_vertex(p[0])
	return st.commit()
