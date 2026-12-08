extends Node3D
## Lunar Walk - builds the whole world in code.
## Attach to the root Node3D of main.tscn.

# ---------------------------------------------------------------- tuning
const PLATFORM_SIZE := Vector3(50.0, 2.0, 50.0)   # top surface sits at y = 0
const PLATFORM2_SIZE := Vector3(14.0, 2.0, 14.0)
const GAP := 4.0                                  # metres between the platforms
const SPAWN := Vector3(0.0, 0.1, 16.0)
const BARRIER_Z := -10.0
const BARRIER_CLEARANCE := 1.3                    # free height under the lintel

const STAR_COUNT := 150
const STAR_DISTANCE := 300.0
const STAR_MIN_SIZE := 0.3
const STAR_MAX_SIZE := 0.7
const ROCK_COUNT := 25

const EARTH_DIRECTION := Vector3(150.0, 180.0, -200.0)   # where Earth hangs in the sky
const EARTH_DISTANCE := 320.0
const EARTH_RADIUS := 24.0

const SUN_ENERGY := 2.4
const EXPOSURE := 1.5

const TEX_SIZE := 512
const NORMAL_STRENGTH := 0.25    # crater relief: 0.15 soft, 0.5 harsh (a NEGATIVE value would turn bowls into domes)
# [count, min radius px, max radius px]   (512 px = 50 m, so 10 px = 1 m)
const CRATER_SPECS := [[6, 45.0, 80.0], [20, 15.0, 30.0], [80, 4.0, 10.0]]

var player: Player
var cam_rig: CameraRig
var footprints: Footprints
var _height := PackedFloat32Array()


func _ready() -> void:
	_register_inputs()
	_build_environment()
	_build_stars()
	_build_earth()
	_build_platforms()
	_build_props()
	_build_barrier()
	_scatter_rocks()
	_spawn_footprints()
	_spawn_player()
	_spawn_companions()
	_spawn_camera()
	_spawn_hud()


# ---------------------------------------------------------------- input
func _register_inputs() -> void:
	_add_key_action("move_forward", [KEY_W])
	_add_key_action("move_back", [KEY_S])
	_add_key_action("move_left", [KEY_A])
	_add_key_action("move_right", [KEY_D])
	_add_key_action("jump", [KEY_SPACE])
	_add_key_action("duck", [KEY_C, KEY_CTRL])
	_add_key_action("toggle_camera", [KEY_V])
	_add_key_action("call_companions", [KEY_F])


func _add_key_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- environment
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = EXPOSURE
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Low sun so the craters throw long shadows.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28.0, -40.0, 0.0)
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _build_stars() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 6
	sphere.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.WHITE
	sphere.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sphere
	mm.instance_count = STAR_COUNT

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in STAR_COUNT:
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.05, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		var s := rng.randf_range(STAR_MIN_SIZE, STAR_MAX_SIZE)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), dir * STAR_DISTANCE))

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ---------------------------------------------------------------- platforms
func _build_platforms() -> void:
	var tex := _make_crater_textures()
	var moon := StandardMaterial3D.new()
	moon.albedo_texture = tex["albedo"]
	moon.normal_enabled = true
	moon.normal_texture = tex["normal"]
	moon.normal_scale = 1.5
	moon.roughness = 1.0
	moon.metallic = 0.0
	moon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var side := _mat(Color(0.55, 0.55, 0.56))

	# Main platform: top at y = 0.
	var p1 := _make_box_body(PLATFORM_SIZE, Vector3(0.0, -1.0, 0.0), side)
	_add_top_plane(p1, Vector2(PLATFORM_SIZE.x, PLATFORM_SIZE.z), moon)

	# Second platform beyond the gap.
	var z2 := -(PLATFORM_SIZE.z * 0.5 + GAP + PLATFORM2_SIZE.z * 0.5)
	var p2 := _make_box_body(PLATFORM2_SIZE, Vector3(0.0, -1.0, z2), side)
	var moon2 := moon.duplicate() as StandardMaterial3D
	moon2.uv1_scale = Vector3(PLATFORM2_SIZE.x / PLATFORM_SIZE.x, PLATFORM2_SIZE.z / PLATFORM_SIZE.z, 1.0)
	moon2.uv1_offset = Vector3(0.5, 0.3, 0.0)
	_add_top_plane(p2, Vector2(PLATFORM2_SIZE.x, PLATFORM2_SIZE.z), moon2)


func _add_top_plane(body: StaticBody3D, size: Vector2, mat: Material) -> void:
	var pm := PlaneMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0.0, 1.0 + 0.01, 0.0)   # body centre is 1 m below the top
	body.add_child(mi)


func _build_props() -> void:
	var m := _mat(Color(0.72, 0.72, 0.70))
	_make_box_body(Vector3(3.0, 1.0, 3.0), Vector3(-5.0, 0.5, 8.0), m)     # 1 m step
	_make_box_body(Vector3(3.0, 2.0, 3.0), Vector3(-8.2, 1.0, 8.0), m)     # 2 m step (needs a longer hold)
	_make_box_body(Vector3(2.0, 0.6, 2.0), Vector3(5.0, 0.3, 4.0), m)


func _build_barrier() -> void:
	var m := _mat(Color(0.6, 0.6, 0.62))
	var half := PLATFORM_SIZE.x * 0.5
	var open_half := 1.5                    # the opening is 3 m wide
	var wall_h := 4.0
	var wall_w := half - open_half
	_make_box_body(Vector3(wall_w, wall_h, 1.0), Vector3(open_half + wall_w * 0.5, wall_h * 0.5, BARRIER_Z), m)
	_make_box_body(Vector3(wall_w, wall_h, 1.0), Vector3(-(open_half + wall_w * 0.5), wall_h * 0.5, BARRIER_Z), m)
	# Lintel above the opening: free height under it = BARRIER_CLEARANCE.
	var lintel_h := wall_h - BARRIER_CLEARANCE
	_make_box_body(Vector3(open_half * 2.0, lintel_h, 1.0), Vector3(0.0, BARRIER_CLEARANCE + lintel_h * 0.5, BARRIER_Z), m)
	# Amber strip under the lintel (visual only).
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color(1.0, 0.6, 0.1)
	amber.emission_enabled = true
	amber.emission = Color(1.0, 0.55, 0.05)
	amber.emission_energy_multiplier = 3.0
	var strip := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(open_half * 2.0 - 0.3, 0.05, 0.6)
	strip.mesh = bm
	strip.material_override = amber
	strip.position = Vector3(0.0, BARRIER_CLEARANCE - 0.03, BARRIER_Z)
	add_child(strip)


func _scatter_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mat := _mat(Color(0.55, 0.55, 0.54))
	for i in ROCK_COUNT:
		var r := rng.randf_range(0.25, 0.8)
		var p := Vector3(rng.randf_range(-23.0, 23.0), 0.0, rng.randf_range(-23.0, 23.0))
		if absf(p.z - BARRIER_Z) < 1.5 or p.distance_to(SPAWN) < 4.0:
			continue
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = mat
		mi.position = p + Vector3(0.0, r * 0.1, 0.0)
		mi.scale = Vector3(1.0, 0.45, rng.randf_range(0.7, 1.2))
		mi.rotation.y = rng.randf() * TAU
		add_child(mi)


# ---------------------------------------------------------------- actors
func _spawn_player() -> void:
	player = Player.new()
	player.name = "Player"
	player.position = SPAWN          # set BEFORE add_child so _ready records the spawn point
	add_child(player)
	player.model.footstep.connect(_on_footstep.bind(player.model))


func _spawn_companions() -> void:
	var cfgs: Array[Dictionary] = [
		{"delay": 0.6, "stop": 2.2, "lat": -1.0, "back": 3.0, "accent": Color(0.2, 0.45, 0.95), "hair": Color(0.08, 0.08, 0.08)},
		{"delay": 1.1, "stop": 3.6, "lat": 1.0, "back": 5.0, "accent": Color(0.2, 0.75, 0.35), "hair": Color(0.35, 0.2, 0.1)},
	]
	for cfg in cfgs:
		var c := Companion.new()
		c.leader = player
		c.follow_delay = cfg["delay"]
		c.stop_distance = cfg["stop"]
		c.lateral_offset = cfg["lat"]
		c.accent = cfg["accent"]
		c.hair = cfg["hair"]
		c.position = SPAWN + Vector3(0.0, 0.0, cfg["back"])
		add_child(c)
		c.model.footstep.connect(_on_footstep.bind(c.model))


func _spawn_camera() -> void:
	cam_rig = CameraRig.new()
	cam_rig.target = player
	add_child(cam_rig)
	player.camera_rig = cam_rig


func _spawn_hud() -> void:
	var hud := GameHud.new()
	hud.camera_rig = cam_rig
	hud.player = player
	add_child(hud)


# ---------------------------------------------------------------- runtime input
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("call_companions"):
		get_tree().call_group("companions", "call_now")


# ---------------------------------------------------------------- earth
func _build_earth() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = EARTH_RADIUS
	sphere.height = EARTH_RADIUS * 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	var tex := _earth_texture()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.9
	mat.emission_enabled = true            # faint glow so the night side is not pure black
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.12
	var earth := MeshInstance3D.new()
	earth.mesh = sphere
	earth.material_override = mat
	earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	earth.position = EARTH_DIRECTION.normalized() * EARTH_DISTANCE
	add_child(earth)


# Oceans, continents, clouds and polar caps from 3D noise sampled on the unit sphere,
# so there is no texture seam and no pinching at the poles.
func _earth_texture() -> ImageTexture:
	var w := 256
	var h := 128
	var land := FastNoiseLite.new()
	land.seed = 5
	land.frequency = 1.4
	land.fractal_octaves = 4
	var cloud := FastNoiseLite.new()
	cloud.seed = 9
	cloud.frequency = 2.6
	cloud.fractal_octaves = 3
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var lat := (0.5 - (float(y) + 0.5) / h) * PI
		for x in w:
			var lon := ((float(x) + 0.5) / w) * TAU
			var p := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var c := Color(0.05, 0.22, 0.55)                       # ocean
			if land.get_noise_3dv(p) > 0.08:
				var dry := clampf(land.get_noise_3dv(p * 2.0) + 0.5, 0.0, 1.0)
				c = Color(0.18, 0.42, 0.20).lerp(Color(0.55, 0.45, 0.25), dry)   # green to desert
			if absf(p.y) > 0.88:
				c = Color(0.92, 0.95, 1.0)                         # polar ice
			var cl := clampf((cloud.get_noise_3dv(p) - 0.05) * 2.2, 0.0, 0.85)
			img.set_pixel(x, y, c.lerp(Color.WHITE, cl))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- footprints
func _spawn_footprints() -> void:
	footprints = Footprints.new()
	add_child(footprints)


# Called by an astronaut model every time a foot plants (see AstronautModel.footstep).
func _on_footstep(left: bool, model: AstronautModel) -> void:
	var b := model.global_transform.basis
	var side := -0.15 if left else 0.15
	var pos := model.global_position + b.x * side - b.z * 0.1      # slightly ahead of the body
	footprints.stamp(pos, model.global_rotation.y)


# ---------------------------------------------------------------- helpers
func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


func _make_box_body(size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	return body


# ---------------------------------------------------------------- craters
func _make_crater_textures() -> Dictionary:
	_height.resize(TEX_SIZE * TEX_SIZE)
	_height.fill(0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for spec in CRATER_SPECS:
		for i in int(spec[0]):
			var r: float = rng.randf_range(spec[1], spec[2])
			var cx := rng.randi_range(0, TEX_SIZE - 1)
			var cy := rng.randi_range(0, TEX_SIZE - 1)
			_stamp_crater(cx, cy, r)

	var albedo_img := Image.create_empty(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	var normal_img := Image.create_empty(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	var last := TEX_SIZE - 1
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var hv := _height[y * TEX_SIZE + x]
			var g := 0.82 - 0.12 * clampf(-hv * 0.02, 0.0, 1.0)
			albedo_img.set_pixel(x, y, Color(g, g, g * 0.98))
			var xl := _height[y * TEX_SIZE + maxi(x - 1, 0)]
			var xr := _height[y * TEX_SIZE + mini(x + 1, last)]
			var yu := _height[maxi(y - 1, 0) * TEX_SIZE + x]
			var yd := _height[mini(y + 1, last) * TEX_SIZE + x]
			var n := Vector3(-(xr - xl) * NORMAL_STRENGTH, (yd - yu) * NORMAL_STRENGTH, 1.0).normalized()
			normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	albedo_img.generate_mipmaps()
	normal_img.generate_mipmaps(true)
	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}


func _stamp_crater(cx: int, cy: int, r: float) -> void:
	var depth := 0.25 * r
	var rim_h := 0.08 * r
	var rim_w := 0.12 * r
	var reach := int(ceil(r * 1.5))
	for y in range(maxi(0, cy - reach), mini(TEX_SIZE, cy + reach + 1)):
		for x in range(maxi(0, cx - reach), mini(TEX_SIZE, cx + reach + 1)):
			var d := Vector2(x - cx, y - cy).length()
			var v := 0.0
			if d < r:
				var q := d / r
				v -= depth * (1.0 - q * q)               # bowl
			var e := (d - r) / rim_w
			v += rim_h * exp(-e * e)                      # raised rim
			_height[y * TEX_SIZE + x] += v
