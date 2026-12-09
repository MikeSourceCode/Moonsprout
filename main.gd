extends Node3D
## Moonsprout - builds the whole world in code.
## Attach to the root Node3D of main.tscn.

# ---------------------------------------------------------------- tuning
const MOON_RADIUS := 60.0                    # tiny planetoid radius (metres)
const SPAWN := Vector3(0.0, MOON_RADIUS + 0.5, 0.0)   # spawn on north pole

const STAR_COUNT := 150
const STAR_DISTANCE := 300.0
const STAR_MIN_SIZE := 0.3
const STAR_MAX_SIZE := 0.7

const EARTH_DIRECTION := Vector3(150.0, 180.0, -200.0)   # where Earth hangs in the sky
const EARTH_DISTANCE := 320.0
const EARTH_RADIUS := 24.0

# Brightness. Godot's Filmic tonemapper is punchy: the old 2.4 / 1.5 clipped the ground to white.
const SUN_ENERGY := 1.0
const FILL_ENERGY := 0.45          # faint earthshine on the astronauts only (keeps faces readable)
const EXPOSURE := 1.0

# Moon surface shader (moon_surface.gdshader)
const CRATER_STRENGTH := 1.0       # relief of craters and pebbles
const GRAIN_STRENGTH := 1.0        # relief of the fine soil grain

# Shadow wall: at 1/3 moon radius on the dark side
const SHADOW_WALL_DISTANCE := MOON_RADIUS / 3.0

var player: Player
var cam_rig: CameraRig
var footprints: Footprints
var _moon_mesh: MeshInstance3D
var _sun: DirectionalLight3D
var _shadow_wall: StaticBody3D


func _ready() -> void:
	_register_inputs()
	_build_environment()
	_build_stars()
	_build_earth()
	_build_moon()
	_build_shadow_wall()
	_spawn_footprints()
	_spawn_player()
	_spawn_companions()
	_spawn_camera()
	_spawn_hud()
	_play_background_music()


# ---------------------------------------------------------------- input
func _register_inputs() -> void:
	_add_key_action("move_forward", [KEY_W])
	_add_key_action("move_back", [KEY_S])
	_add_key_action("move_left", [KEY_A])
	_add_key_action("move_right", [KEY_D])
	_add_key_action("jump", [KEY_SPACE])
	_add_key_action("duck", [KEY_C, KEY_CTRL])
	_add_key_action("toggle_camera", [KEY_V])
	_add_key_action("sprint", [KEY_SHIFT])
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
	env.ambient_light_color = Color(0.10, 0.10, 0.12)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = EXPOSURE
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Low sun so the craters throw long shadows.
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-28.0, -40.0, 0.0)
	_sun.light_energy = SUN_ENERGY
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 90.0
	add_child(_sun)

	# Faint cool "earthshine" from the opposite side, so the fronts of the astronauts (their
	# faces) are not pitch black. It skips render layer 2, where the ground lives, which keeps
	# the crater relief contrasty.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 140.0, 0.0)
	fill.light_energy = FILL_ENERGY
	fill.light_color = Color(0.72, 0.82, 1.0)
	fill.light_specular = 0.0
	fill.shadow_enabled = false
	fill.light_cull_mask = 1
	add_child(fill)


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


# ---------------------------------------------------------------- moon planetoid
func _build_moon() -> void:
	var shader := ResourceLoader.load("res://moon_surface.gdshader")
	var moon_mat := ShaderMaterial.new()
	moon_mat.shader = shader
	moon_mat.set_shader_parameter("crater_strength", CRATER_STRENGTH)
	moon_mat.set_shader_parameter("grain_strength", GRAIN_STRENGTH)
	moon_mat.set_shader_parameter("high_quality", false)

	# Moon sphere
	var sphere := SphereMesh.new()
	sphere.radius = MOON_RADIUS
	sphere.height = MOON_RADIUS * 2.0
	# Fine tessellation: the collision shape is a perfect sphere, the mesh is a polygon inscribed in
	# it. At 64 x 32 the ground could sit ~10 cm below where feet and boot prints are, at
	# 192 x 96 it is under 1 cm. (The shader overrides the normals, so shading is not affected.)
	sphere.radial_segments = 192
	sphere.rings = 96

	var mi := MeshInstance3D.new()
	mi.mesh = sphere
	mi.material_override = moon_mat

	# Collision body
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = MOON_RADIUS
	col.shape = shape
	body.add_child(col)
	body.add_child(mi)
	add_child(body)


# ---------------------------------------------------------------- actors
func _spawn_player() -> void:
	player = Player.new()
	player.name = "Player"
	player.position = SPAWN
	player.moon_center = Vector3.ZERO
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
		# Spawn companions around player on sphere surface
		var angle: float = cfg["lat"] * 0.5
		var dir := Vector3(sin(angle), 0.1, cos(angle)).normalized()
		c.position = dir * (MOON_RADIUS + 0.5)
		c.moon_center = Vector3.ZERO
		add_child(c)
		c.model.footstep.connect(_on_footstep.bind(c.model))


func _spawn_camera() -> void:
	cam_rig = CameraRig.new()
	cam_rig.target = player
	cam_rig.moon_center = Vector3.ZERO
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
	# Find the walker that owns this model
	var walker := model.get_parent()
	if walker is SphereWalker:
		var b := model.global_transform.basis
		var side := -0.15 if left else 0.15
		var pos := model.global_position + b.x * side - b.z * 0.1
		var up_dir: Vector3 = (pos - walker.moon_center).normalized()
		footprints.stamp(pos, -b.z, up_dir)       # the model faces -Z


func _play_background_music() -> void:
	var audio_player := AudioStreamPlayer.new()
	var stream := ResourceLoader.load("res://audio/road_trip.mp3")
	if stream:
		audio_player.stream = stream
		audio_player.volume_db = -10.0
		audio_player.autoplay = true
		add_child(audio_player)


# ---------------------------------------------------------------- shadow wall
func _build_shadow_wall() -> void:
	# Invisible wall at 1/3 moon radius on the dark side (opposite sun direction)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 1 << 1 | 1 << 2  # player + companions
	wall.name = "ShadowWall"
	
	# Simple approach: a large box at the shadow boundary, spanning the moon height
	# Width covers the terminator region, height covers full sphere, depth is thin
	var radius := SHADOW_WALL_DISTANCE
	var height := MOON_RADIUS * 2.5
	var width := MOON_RADIUS * 1.5  # covers ~90 degrees of arc
	var depth := 1.0
	
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, depth)
	
	var col := CollisionShape3D.new()
	col.shape = shape
	wall.add_child(col)
	add_child(wall)
	_shadow_wall = wall


func _update_shadow_wall() -> void:
	if _shadow_wall == null or _sun == null:
		return
	
	# Dark side is opposite to sun direction (projected to horizontal plane)
	var sun_dir := -_sun.global_transform.basis.z
	sun_dir.y = 0.0
	if sun_dir.length() < 0.001:
		sun_dir = Vector3(0.0, 0.0, -1.0)
	sun_dir = sun_dir.normalized()
	
	# Rotate wall so its concave side faces the dark side (away from sun)
	# The wall arc spans 0 to PI in local XZ, opening toward +X
	# We want the opening to face sun_dir (so dark side is blocked)
	var angle := atan2(sun_dir.x, sun_dir.z)
	_shadow_wall.global_rotation = Vector3(0.0, angle, 0.0)
	_shadow_wall.global_position = Vector3.ZERO


func _process(delta: float) -> void:
	_update_shadow_wall()
