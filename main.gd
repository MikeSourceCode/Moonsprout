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

var player: Astronaut                # whoever leads right now (the one you steer)
var crew: Array[Astronaut] = []      # crew[0] leads, the others follow; rotated by _cycle_lead()
var lander: Lander
var hud: GameHud
var cam_rig: CameraRig
var footprints: Footprints
var _moon_mesh: MeshInstance3D
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _env: Environment
var _moon_mat: ShaderMaterial
var stage: Stage                     # the planet being played (stage_def.gd)
var _shadow_wall: StaticBody3D
var pause_menu: PauseMenu
var playtime := 0.0                  # seconds actually played (the clock stops while paused)
var _pending_camera := {}


func _ready() -> void:
	add_to_group("saveable")
	_register_inputs()
	stage = Stage.new()
	stage.setup(self, StageDef.current_id())
	add_child(stage)
	_build_environment()
	_build_stars()
	_build_earth()
	_build_moon()
	stage.apply_look(_env, _sun, _fill, _moon_mat)
	if StageDef.has_wall():
		_build_shadow_wall()                       # only the moon has a dark side to keep out of
	_spawn_footprints()
	_spawn_lander()
	_spawn_world()
	stage.build_scenery()
	_spawn_crew()
	_spawn_camera()
	_spawn_hud()
	GameSettings.load_settings()
	_play_background_music()
	_spawn_pause_menu()
	# Coming from a Load: put the saved state on the freshly built world.
	var loaded := SaveGame.apply_pending(get_tree())
	if loaded != "":
		hud.show_toast("Loaded: " + loaded)
	elif not StageDef.carry.is_empty():
		_apply_carry()
	if loaded == "" and Intro.should_play():
		intro = Intro.new()
		intro.name = "Intro"
		add_child(intro)                         # last, so it sees input first (Space skips)
		intro.start(self)


## Arriving from another planet: the ship's cargo, the bags, blueprints and research come along.
func _apply_carry() -> void:
	var c: Dictionary = StageDef.carry
	StageDef.carry = {}
	lander.inventory.from_array(c.get("ship", []))
	var bags: Dictionary = c.get("bags", {})
	for a in crew:
		if bags.has(String(a.role.id)):
			a.inventory.from_array(bags[String(a.role.id)])
	lander.top_up(Lander.ESSENTIAL)
	lander.top_up(StageDef.current_def().get("supplies", {}))
	for k in c.get("unlocked", []):
		world.unlock(str(k))
	world.research_points = int(c.get("research", 0))
	if hud != null:
		hud.show_toast("Cargo and blueprints came along from the last world")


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
	_add_key_action("skill", [KEY_Q])                # the lead's skill / tool
	_add_key_action("switch_character", [KEY_TAB])   # next crew member takes the lead
	_add_key_action("switch_character_prev", [])      # Shift+Tab: the previous one (added below)
	_add_key_action("interact", [KEY_E])             # open the lander cargo bay when close
	_add_key_action("inventory", [KEY_I])            # your own 2x2 bag, anywhere
	_add_key_action("build_mode", [KEY_B])           # engineer: place stations
	_add_key_action("build_next", [KEY_BRACKETRIGHT])
	_add_key_action("build_prev", [KEY_BRACKETLEFT])
	_add_key_action("build_place", [KEY_ENTER, KEY_KP_ENTER])
	_add_key_action("takeoff", [KEY_T])              # at the lander, once the mission is done
	_add_key_action("eat", [KEY_H])                  # eat a hot meal
	_add_key_action("photo_mode", [KEY_P])           # selfie time
	_add_key_action("quick_save", [KEY_F5])
	_add_key_action("quick_load", [KEY_F9])
	var back := InputEventKey.new()
	back.physical_keycode = KEY_TAB
	back.shift_pressed = true
	InputMap.action_add_event("switch_character_prev", back)
	GameSettings.load_settings()                      # dead zones need the saved values
	Gamepad.register_actions()                        # controller buttons and sticks


func _add_key_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)


## Every input event passes here first, so the on-screen hints can follow the last device used.
func _input(event: InputEvent) -> void:
	Gamepad.note_event(event)
	# Controller chord: hold Back (View), then A = quick save, B = quick load.
	if event is InputEventJoypadButton and event.pressed and not get_tree().paused \
			and Input.is_joy_button_pressed(event.device, JOY_BUTTON_BACK):
		if event.button_index == JOY_BUTTON_A:
			get_viewport().set_input_as_handled()
			save_to_slot(SaveGame.QUICK_SLOT)
		elif event.button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			load_from_slot(SaveGame.QUICK_SLOT)
		elif event.button_index == JOY_BUTTON_X:
			get_viewport().set_input_as_handled()
			start_selfie()


var selfie: SelfieMode

## Photo mode: the crew pose for a selfie (P, or Back+X on a controller).
func start_selfie() -> void:
	if selfie == null:
		selfie = SelfieMode.new()
		selfie.main_node = self
		add_child(selfie)
	var intro_on: bool = intro != null and is_instance_valid(intro) and not intro.done
	if player != null and player.health > 0 and not intro_on and not takeoff_running() and not get_tree().paused:
		selfie.begin(player)


func takeoff_running() -> bool:
	return takeoff != null and is_instance_valid(takeoff) and takeoff.is_inside_tree() and takeoff.get("active") == true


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
	_env = env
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
	_fill = fill
	add_child(fill)


func _build_stars() -> void:
	if not bool(StageDef.current_def()["stars"]):
		return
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
	_moon_mat = moon_mat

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
## The three crew members. Each has a Role (roles/*.gd) that decides look, tool and skill.
## To add a character: write a Role subclass and add a line here.
func _spawn_crew() -> void:
	var members: Array[Dictionary] = [
		{"role": ExplorerRole.new(), "pos": SPAWN, "kit": {"ration_pack": 2, "oxygen_canister": 1}},
		{"role": EngineerRole.new(), "pos": (SPAWN + Vector3(-2.5, 0.0, 2.5)).normalized() * (MOON_RADIUS + 0.5), "kit": {"aluminium_strut": 4}},
		{"role": ScientistRole.new(), "pos": (SPAWN + Vector3(2.5, 0.0, 4.0)).normalized() * (MOON_RADIUS + 0.5), "kit": {"sample_container": 2}},
	]
	for m in members:
		var a := Astronaut.new()
		a.role = m["role"]
		a.name = (m["role"] as Role).title
		a.position = m["pos"]
		a.moon_center = Vector3.ZERO
		for id in m["kit"]:
			a.inventory.add(id, m["kit"][id])
		add_child(a)
		a.model.footstep.connect(_on_footstep.bind(a.model))
		crew.append(a)
	_assign_roles_in_order()


## crew[0] leads; crew[1] and crew[2] take the follower slots.
func _assign_roles_in_order() -> void:
	player = crew[0]
	crew[0].make_lead()
	for i in range(1, crew.size()):
		crew[i].make_follower(crew[0], i - 1)
	if hud != null:
		hud.set_lead(player)


## Rotate the lead: the next character steps up, the old lead drops to the back of the line.
func _cycle_lead(step := 1) -> void:
	if step >= 0:
		var old: Astronaut = crew.pop_front()
		crew.append(old)
	else:
		crew.push_front(crew.pop_back())             # the last in line steps up
	_assign_roles_in_order()


func _spawn_lander() -> void:
	lander = Lander.new()
	lander.name = "Lander"
	add_child(lander)
	# Off to the side of the spawn: not toward the shadow wall, not toward the crew's start.
	var sun_dir := -_sun.global_transform.basis.z
	sun_dir.y = 0.0
	sun_dir = sun_dir.normalized()
	var side := sun_dir.cross(Vector3.UP).normalized()
	var arc := 13.0 / MOON_RADIUS                      # about 13 m from the spawn point
	var dir := (Vector3.UP * cos(arc) + side * sin(arc)).normalized()
	lander.place(Vector3.ZERO, MOON_RADIUS, dir, SPAWN)


var world: WorldState
var boss_fight: BossFight
var gate: DarkGate                     # the moon's objective ...
var goal: Goal                         # ... or the other planets'
var intro: Intro
var takeoff: Takeoff


## True while a cutscene owns the screen (the landing, or the leaving and its summary card).
func cutscene_active() -> bool:
	return (intro != null and not intro.done) or takeoff != null


## Offered by the HUD once the mission is done. Needs the crew close to the lander.
func start_takeoff() -> void:
	if cutscene_active() or not Takeoff.objectives_met(get_tree()):
		return
	if not Takeoff.crew_gathered(get_tree(), lander):
		get_tree().call_group("astronauts", "call_now")
		hud.show_toast("Gather the whole crew at the lander first. They are on their way.")
		return
	takeoff = Takeoff.new()
	takeoff.name = "Takeoff"
	add_child(takeoff)                           # last, so it sees input first (Space skips)
	takeoff.start(self)
var build_mode: BuildMode

func _spawn_world() -> void:
	world = WorldState.new()
	world.name = "World"
	add_child(world)
	world.spawn_defaults(-_sun.global_transform.basis.z)
	build_mode = BuildMode.new()
	build_mode.main_node = self
	add_child(build_mode)
	var def := StageDef.current_def()
	if StageDef.has_boss():
		boss_fight = BossFight.new()
		add_child(boss_fight)
	elif StageDef.has_gate():
		gate = DarkGate.new()
		gate.name = "DarkGate"
		gate.setup(_shadow_wall, -_sun.global_transform.basis.z, SHADOW_WALL_DISTANCE)
		add_child(gate)
	else:
		goal = Goal.new()
		add_child(goal)
		goal.setup(def["goal"])
	stage.scatter_finds(world)


func _spawn_camera() -> void:
	cam_rig = CameraRig.new()
	cam_rig.target = player
	cam_rig.moon_center = Vector3.ZERO
	add_child(cam_rig)
	for a in crew:
		a.camera_rig = cam_rig


func _spawn_hud() -> void:
	hud = GameHud.new()
	hud.camera_rig = cam_rig
	hud.lander = lander
	hud.switch_requested.connect(_cycle_lead)
	hud.takeoff_requested.connect(start_takeoff)
	add_child(hud)
	hud.set_lead(player)


# ---------------------------------------------------------------- runtime input
func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("call_companions"):
		get_tree().call_group("astronauts", "call_now")
	elif event.is_action_pressed("switch_character_prev"):
		_cycle_lead(-1)                                  # before "switch_character": Tab matches Shift+Tab too
	elif event.is_action_pressed("switch_character"):
		_cycle_lead()
	elif event.is_action_pressed("eat"):
		if not player.eat():
			hud.show_toast("No hot meal in %s's bag" % player.role.title)
	elif event.is_action_pressed("photo_mode"):
		start_selfie()
	elif event.is_action_pressed("quick_save"):
		save_to_slot(SaveGame.QUICK_SLOT)
	elif event.is_action_pressed("quick_load"):
		load_from_slot(SaveGame.QUICK_SLOT)


# ---------------------------------------------------------------- pause menu, saving
func _process(delta: float) -> void:
	playtime += delta


func _spawn_pause_menu() -> void:
	pause_menu = PauseMenu.new()
	pause_menu.main = self
	add_child(pause_menu)


## Save into a slot (0 = quick save, 1 to 3 = manual). Shows a message either way.
func save_to_slot(slot: int) -> bool:
	var ok := SaveGame.write_slot(get_tree(), slot)
	if hud != null:
		hud.show_toast(("Saved: " + SaveGame.slot_label(slot)) if ok else ("Save failed: " + SaveGame.last_error))
	return ok


## Load a slot. On success the scene reloads (so this node goes away on the next frame).
func load_from_slot(slot: int) -> bool:
	var ok := SaveGame.request_load(get_tree(), slot)
	if not ok and hud != null:
		hud.show_toast("Cannot load %s: %s" % [SaveGame.slot_label(slot), SaveGame.last_error])
	return ok


# The game itself is a saveable too (see save_game.gd): who leads, the play time, the camera.
func save_key() -> String:
	return "game"


func save_data() -> Dictionary:
	var order: Array = []
	for a in crew:
		order.append(String(a.role.id))
	return {
		"order": order,
		"lead": player.role.title,
		"playtime": playtime,
		"stage": StageDef.current_id(),
		"finished": StageDef.finished.duplicate(),
		"camera": {"heading": SaveGame.v3(cam_rig.get_heading()), "pitch": cam_rig.get_pitch()},
	}


func load_data(d: Dictionary) -> void:
	var fin: Variant = d.get("finished", [])
	if fin is Array:
		StageDef.finished = (fin as Array).duplicate()
	playtime = float(d.get("playtime", 0.0))
	var order: Variant = d.get("order", [])
	if order is Array and (order as Array).size() == crew.size():
		var sorted: Array[Astronaut] = []
		for id in order:
			for a in crew:
				if String(a.role.id) == str(id) and not sorted.has(a):
					sorted.append(a)
		if sorted.size() == crew.size():
			crew = sorted
	var cam: Variant = d.get("camera", {})
	_pending_camera = cam if cam is Dictionary else {}


## Runs after every saveable has loaded: the new lead and the followers' histories start fresh.
func after_load() -> void:
	_assign_roles_in_order()
	if cam_rig != null and not _pending_camera.is_empty():
		cam_rig.restore(SaveGame.to_v3(_pending_camera.get("heading"), cam_rig.get_heading()), float(_pending_camera.get("pitch", -0.3)))
	_pending_camera = {}


# ---------------------------------------------------------------- earth
func _build_earth() -> void:
	if not bool(StageDef.current_def()["earth"]):
		return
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
	audio_player.name = "Music"
	var stream := ResourceLoader.load("res://audio/road_trip.mp3")
	if stream:
		if "loop" in stream:
			stream.loop = true                 # keep playing when the track ends
		audio_player.stream = stream
		audio_player.bus = GameSettings.MUSIC_BUS   # volume and on/off come from the pause menu settings
		audio_player.volume_db = -10.0
		audio_player.autoplay = true
		add_child(audio_player)

# ---------------------------------------------------------------- shadow wall
# An invisible wall at 1/3 of the moon radius from the centre, toward the dark side (the way the
# sunlight travels), so nobody wanders into the dark. It lives on its own physics layer (4):
# astronauts collide with it, the camera's spring arm (layer 1 only) does not.
func _build_shadow_wall() -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1 << 3
	wall.collision_mask = 0
	wall.name = "ShadowWall"

	# Wide and tall enough to span the whole circle where this plane cuts the moon.
	var shape := BoxShape3D.new()
	shape.size = Vector3(MOON_RADIUS * 2.4, MOON_RADIUS * 2.6, 1.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	wall.add_child(col)
	add_child(wall)
	_shadow_wall = wall

	# The sun does not move, so place it once: normal = horizontal sun travel direction.
	var sun_dir := -_sun.global_transform.basis.z
	sun_dir.y = 0.0
	if sun_dir.length() < 0.001:
		sun_dir = Vector3(0.0, 0.0, -1.0)
	sun_dir = sun_dir.normalized()
	wall.global_transform = Transform3D(Basis(Vector3.UP, atan2(sun_dir.x, sun_dir.z)), sun_dir * SHADOW_WALL_DISTANCE)
