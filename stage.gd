class_name Stage
extends Node
## Turns a StageDef (stage_def.gd) into a world: the light, the sky, the fog, things hanging in the sky, and
## the scenery scattered over the ground. main.gd creates one, calls apply_look() once the sun and the
## ground exist and build_scenery() once the lander and stations are placed. The ground colours and relief
## go through the moon material (moon_surface.gdshader).
##
## While running it keeps the sky's "up" pointing away from the planet under the camera.

const R := 60.0

var def: Dictionary = {}
var id := ""
var main: Node3D
var sky_mat: ShaderMaterial
var scenery_count := 0
var _env: Environment
var _sun: DirectionalLight3D


func setup(main_node: Node3D, stage_id: String) -> void:
	main = main_node
	id = stage_id
	def = StageDef.get_def(stage_id)
	name = "Stage"


## Light, sky, fog, ground material, sky bodies.
func apply_look(env: Environment, sun: DirectionalLight3D, fill: DirectionalLight3D, ground: ShaderMaterial) -> void:
	_env = env
	_sun = sun
	sun.light_color = def["sun_color"]
	sun.light_energy = float(def["sun_energy"])
	fill.light_color = def["fill_color"]
	fill.light_energy = float(def["fill_energy"])
	env.ambient_light_color = def["ambient_color"]
	env.ambient_light_energy = float(def["ambient_energy"])

	ground.set_shader_parameter("light_soil", def["soil_light"])
	ground.set_shader_parameter("dark_soil", def["soil_dark"])
	ground.set_shader_parameter("crater_strength", float(def["crater_strength"]))
	ground.set_shader_parameter("grain_strength", float(def["grain_strength"]))
	ground.set_shader_parameter("pebble_strength", float(def["pebble_strength"]))
	ground.set_shader_parameter("rugged", float(def["rugged"]))
	ground.set_shader_parameter("ripple", float(def["ripple"]))
	ground.set_shader_parameter("sparkle", float(def["sparkle"]))
	ground.set_shader_parameter("ice", float(def["ice"]))
	ground.set_shader_parameter("sparkle_color", Color(0.85, 0.95, 1.0) if float(def["ice"]) > 0.0 else Color(1.0, 0.8, 1.0))

	var sky_def: Dictionary = def["sky"]
	if not sky_def.is_empty():
		sky_mat = ShaderMaterial.new()
		sky_mat.shader = load("res://stage_sky.gdshader")
		sky_mat.set_shader_parameter("horizon_color", sky_def["horizon"])
		sky_mat.set_shader_parameter("zenith_color", sky_def["zenith"])
		sky_mat.set_shader_parameter("haze_color", sky_def["haze"])
		sky_mat.set_shader_parameter("sun_color", sky_def["sun_glow"])
		sky_mat.set_shader_parameter("dust", float(sky_def["dust"]))
		sky_mat.set_shader_parameter("sparkle", float(sky_def["sparkle"]))
		sky_mat.set_shader_parameter("stars", float(sky_def["stars"]))
		sky_mat.set_shader_parameter("aurora", float(sky_def["aurora"]))
		if sky_def.has("aurora_a"):
			sky_mat.set_shader_parameter("aurora_a", sky_def["aurora_a"])
			sky_mat.set_shader_parameter("aurora_b", sky_def["aurora_b"])
		sky_mat.set_shader_parameter("sun_dir", sun.global_transform.basis.z)     # toward the sun
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var fog: Dictionary = def["fog"]
	if not fog.is_empty():
		env.fog_enabled = true
		env.fog_light_color = fog["color"]
		env.fog_density = float(fog["density"])
		env.fog_sky_affect = 0.0
	for b in def["bodies"]:
		_sky_body(b)


func _process(_delta: float) -> void:
	if sky_mat == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.length() > 1.0:
		sky_mat.set_shader_parameter("up", cam.global_position.normalized())


# ---------------------------------------------------------------- things in the sky
func _sky_body(b: Dictionary) -> void:
	var rad: float = b["radius"]
	var sphere := SphereMesh.new()
	sphere.radius = rad
	sphere.height = rad * 2.0
	sphere.radial_segments = 40
	sphere.rings = 20
	var mat := StandardMaterial3D.new()
	mat.albedo_color = b["color"]
	mat.roughness = 1.0
	mat.emission_enabled = true
	mat.emission = b["color"]
	mat.emission_energy_multiplier = float(b["glow"])
	var holder := Node3D.new()
	holder.position = (b["dir"] as Vector3).normalized() * float(b["dist"])
	main.add_child(holder)
	var mi := MeshInstance3D.new()
	mi.mesh = sphere
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	if b.get("ring", false):
		var ring := TorusMesh.new()
		ring.inner_radius = rad * 1.25
		ring.outer_radius = rad * 1.95
		ring.rings = 64
		ring.ring_segments = 8
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.95, 0.78, 0.95)
		rm.emission_enabled = true
		rm.emission = Color(0.95, 0.78, 0.95)
		rm.emission_energy_multiplier = 0.35
		var r := MeshInstance3D.new()
		r.mesh = ring
		r.material_override = rm
		r.scale = Vector3(1.0, 0.04, 1.0)
		r.rotation_degrees = Vector3(24.0, 0.0, 14.0)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(r)


# ---------------------------------------------------------------- scenery
## Scatter the planet's rocks, crystals or ice spikes. Deterministic (seeded by the stage), so a loaded game
## rebuilds the same ground. Keeps clear of the lander, the spawn, the stations and the dark-side gate.
func build_scenery() -> void:
	var sc: Dictionary = def["scenery"]
	if sc.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + 11
	var keep_out: Array = [[Vector3.UP * R, 15.0]]
	if main.get("lander") != null:
		keep_out.append([main.lander.global_position.normalized() * R, 14.0])
	for g in ["stations", "beacons", "floodlights", "pickups", "drones"]:
		for n in get_tree().get_nodes_in_group(g):
			keep_out.append([(n as Node3D).global_position.normalized() * R, 5.0])
	var gate := get_tree().get_first_node_in_group("dark_gate")
	if gate != null:
		keep_out.append([gate.gate_point().normalized() * R, 12.0])

	var kind: String = sc["kind"]
	var total: int = int(sc["count"])
	var big: int = int(sc["big"])
	var spots: Array = []                                   # [{dir, big}]
	var guard := 0
	while spots.size() < total + big and guard < 6000:
		guard += 1
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if d.length() < 0.2:
			continue
		d = d.normalized()
		var ok := true
		for k in keep_out:
			if d.dot((k[0] as Vector3).normalized()) > cos(float(k[1]) / R):
				ok = false
				break
		if ok:
			spots.append({"dir": d, "big": spots.size() < big})
	match kind:
		"rocks":
			_rocks(spots, rng)
		"crystals":
			_crystals(spots, rng)
		"ice":
			_ice(spots, rng)
	scenery_count = spots.size()


func _frame(d: Vector3, rng: RandomNumberGenerator) -> Basis:
	var any := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	var fwd := any.rotated(d, rng.randf() * TAU)
	return Basis(fwd.cross(d).normalized(), d, fwd).orthonormalized()


func _multi(parent: Node3D, mesh: Mesh, mat: Material, xforms: Array, colors: Array = []) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.extra_cull_margin = 200.0
	parent.add_child(mi)


func _collider(parent: Node3D, at: Vector3, basis: Basis, shape: Shape3D, local := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(basis, at)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = local
	body.add_child(cs)
	parent.add_child(body)


func _rocks(spots: Array, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Scenery"
	main.add_child(root)
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 7
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	var xf: Array = []
	var cols: Array = []
	var light: Color = def["soil_light"]
	var dark: Color = def["soil_dark"]
	for s in spots:
		var d: Vector3 = s["dir"]
		var size := rng.randf_range(1.1, 2.3) if s["big"] else (rng.randf_range(0.25, 0.8) if rng.randf() < 0.75 else rng.randf_range(0.8, 1.3))
		var b := _frame(d, rng)
		var sx := size * rng.randf_range(0.8, 1.5)
		var sy := size * rng.randf_range(0.5, 0.95)
		var sz := size * rng.randf_range(0.8, 1.3)
		var basis := b * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3(sx, sy, sz))
		var at := d * (R - 0.02) + d * (sy * 0.18)
		xf.append(Transform3D(basis, at))
		cols.append((dark.lerp(light, rng.randf()) * rng.randf_range(0.55, 0.95)).darkened(0.1))
		if s["big"]:
			var sh := SphereShape3D.new()
			sh.radius = maxf(sx, sz) * 0.42
			_collider(root, at, b, sh)
	_multi(root, mesh, mat, xf, cols)


func _crystals(spots: Array, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Scenery"
	main.add_child(root)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.22
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 1
	var palette := [Color(1.0, 0.45, 0.85), Color(0.55, 0.45, 1.0), Color(0.35, 0.95, 0.95), Color(0.95, 0.65, 1.0)]
	var mats: Array = []
	for c in palette:
		var m := StandardMaterial3D.new()
		m.albedo_color = (c as Color).darkened(0.25)
		m.roughness = 0.2
		m.metallic = 0.1
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.9
		mats.append(m)
	var groups: Array = [[], [], [], []]
	for s in spots:
		var d: Vector3 = s["dir"]
		var b := _frame(d, rng)
		var ci := rng.randi() % palette.size()
		var shards := 1 if s["big"] else rng.randi_range(2, 4)
		for i in shards:
			var h := rng.randf_range(2.6, 4.4) if s["big"] else rng.randf_range(0.35, 1.7)
			var w := h * rng.randf_range(0.35, 0.55) if s["big"] else rng.randf_range(0.5, 1.1)
			var off := b.x * rng.randf_range(-0.6, 0.6) + b.z * rng.randf_range(-0.6, 0.6) if not s["big"] else Vector3.ZERO
			var lean := b * Basis(b.z, rng.randf_range(-0.35, 0.35)) * Basis(b.x, rng.randf_range(-0.35, 0.35))
			var basis := lean * Basis.from_scale(Vector3(w, h, w))
			var base := d * (R - 0.05) + off
			var at := base + lean.y * (h * 0.5)
			groups[ci].append(Transform3D(basis, at))
			if s["big"]:
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.3 * w
				cyl.height = h
				_collider(root, at, lean, cyl)
	for i in palette.size():
		_multi(root, mesh, mats[i], groups[i])


func _ice(spots: Array, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Scenery"
	main.add_child(root)
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.3
	spike.height = 1.0
	spike.radial_segments = 5
	spike.rings = 1
	var mats: Array = []
	for c in [Color(0.65, 0.88, 1.0), Color(0.38, 0.62, 0.95)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.08
		m.metallic = 0.0
		m.metallic_specular = 0.9
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.25
		mats.append(m)
	var groups: Array = [[], []]
	for s in spots:
		var d: Vector3 = s["dir"]
		var b := _frame(d, rng)
		var ci := rng.randi() % 2
		var n := 1 if s["big"] else rng.randi_range(1, 3)
		for i in n:
			var h := rng.randf_range(2.4, 4.2) if s["big"] else rng.randf_range(0.3, 1.5)
			var w := rng.randf_range(0.9, 1.5) if s["big"] else rng.randf_range(0.4, 1.0)
			var off := b.x * rng.randf_range(-0.5, 0.5) + b.z * rng.randf_range(-0.5, 0.5) if not s["big"] else Vector3.ZERO
			var lean := b * Basis(b.z, rng.randf_range(-0.3, 0.3)) * Basis(b.x, rng.randf_range(-0.3, 0.3))
			var basis := lean * Basis.from_scale(Vector3(w, h, w))
			var at := d * (R - 0.05) + off + lean.y * (h * 0.5)
			groups[ci].append(Transform3D(basis, at))
			if s["big"]:
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.28 * w
				cyl.height = h
				_collider(root, at, lean, cyl)
	for i in 2:
		_multi(root, spike, mats[i], groups[i])
