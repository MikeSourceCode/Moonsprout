class_name Lander
extends Node3D
## The crew's lunar landing module: a scenery piece you can walk up to. Standing near it the HUD
## offers to open the cargo bay (storage, food, materials, life support).
##
## Built from primitives, +Y is up from the ground, the hatch faces local +Z.
## Place it with Lander.place(); ask is_near(point) for the interaction range.

const INTERACT_RADIUS := 7.0         # metres from the middle of the lander, along the ground

## What the ship carries (8x8, shared by the crew). Starter supplies; saved with the game.
const STARTER := {
	"equipment_crate": 6, "suit_parts": 3, "sample_container": 12, "battery": 8,
	"ration_pack": 40, "freeze_dried_meal": 24, "seed_tray": 6,
	"aluminium_strut": 30, "solar_panel": 4, "fastener_box": 15, "sealant_tube": 9,
	"oxygen_canister": 10, "water_tank": 4, "filter_cartridge": 7,
	# Enough aboard to finish a mission without hunting: hot meals for the scouts, the two rare finds the
	# Moon's beacons ask for, scrap for floodlights. Finding more out there is a shortcut, never a must.
	"hot_meal": 6, "glow_crystal": 3, "ancient_chip": 2, "scrap": 16,
}

## Topped up on every new world (after carry-over) so the ship can always finish the mission.
const ESSENTIAL := {
	"battery": 12, "solar_panel": 6, "aluminium_strut": 30, "fastener_box": 15, "sealant_tube": 9,
	"sample_container": 12, "hot_meal": 6, "glow_crystal": 3, "ancient_chip": 2, "scrap": 16,
}

var inventory := Inventory.new(8, 8)

## Parts the landing and take-off cutscenes animate (intro.gd). Defaults = the finished, parked look.
var hatch: Node3D                    # swings open on a hinge at its top edge
var ladder: Node3D                   # scales out from the hatch
var cargo: Node3D                    # the crates and camp props; each child pops in on its own
var _engine_snd: AudioStreamPlayer3D
var _flames: Array[MeshInstance3D] = []      # outer, inner cone per nozzle (4 legs + main engine)
var _flame_base: Array[float] = []
var _flame_light: OmniLight3D
var thrust := 0.0

var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	add_to_group("saveable")
	add_to_group("lander")
	for id in STARTER:
		inventory.add(id, STARTER[id])
	top_up(StageDef.current_def().get("supplies", {}))
	inventory.sort_items()
	_build()


## Make sure the ship holds at least these amounts (adds only what is missing).
func top_up(wanted: Dictionary) -> void:
	for id in wanted:
		var missing := int(wanted[id]) - inventory.count_of(id)
		if missing > 0:
			inventory.add(id, missing)


# ---------------------------------------------------------------- saving (see save_game.gd)
func save_key() -> String:
	return "lander"


func save_data() -> Dictionary:
	return {"inventory": inventory.to_array()}


func load_data(d: Dictionary) -> void:
	if d.has("inventory"):
		inventory.from_array(d["inventory"])


## Stand the lander on the ground at `dir` (direction from the moon centre), hatch toward `face_toward`.
func place(moon_center: Vector3, radius: float, dir: Vector3, face_toward: Vector3) -> void:
	var up := dir.normalized()
	var back := SphereWalker.tangent(face_toward - (moon_center + up * radius), up)
	if back == Vector3.ZERO:
		back = SphereWalker.any_tangent(up)
	var right := up.cross(back).normalized()
	global_transform = Transform3D(Basis(right, up, back), moon_center + up * (radius - 0.02))


func is_near(point: Vector3) -> bool:
	return global_position.distance_to(point) <= INTERACT_RADIUS


func _process(delta: float) -> void:
	_t += delta
	if _beacon_mat != null:
		var pulse := 0.5 + 0.5 * sin(_t * 3.0)
		_beacon_mat.emission_energy_multiplier = 0.4 + 2.6 * pulse


# ---------------------------------------------------------------- model
func _build() -> void:
	var gold := Role.mat(Color(0.86, 0.66, 0.22), 0.35, 0.85)
	var grey := Role.mat(Color(0.74, 0.76, 0.79), 0.5, 0.3)
	var dark := Role.mat(Color(0.12, 0.14, 0.2), 0.2, 0.6)
	var steel := Role.mat(Color(0.5, 0.52, 0.56), 0.45, 0.7)
	var pad_m := Role.mat(Color(0.62, 0.63, 0.66), 0.6, 0.4)

	# Descent stage: gold-foil octagon, with the engine bell underneath.
	var descent := Role.cyl(self, 1.8, 1.5, Vector3(0.0, 1.6, 0.0), gold)
	(descent.mesh as CylinderMesh).radial_segments = 8
	Role.cyl(self, 0.55, 0.6, Vector3(0.0, 0.62, 0.0), steel, Vector3.ZERO, 0.22)

	# Ascent stage: grey cabin, front windows, hatch, thruster blocks.
	Role.box(self, Vector3(2.5, 1.8, 2.1), Vector3(0.0, 3.25, 0.0), grey)
	Role.box(self, Vector3(0.5, 0.45, 0.06), Vector3(-0.55, 3.6, 1.07), dark)       # window
	Role.box(self, Vector3(0.5, 0.45, 0.06), Vector3(0.55, 3.6, 1.07), dark)        # window
	Role.box(self, Vector3(0.7, 0.75, 0.04), Vector3(0.0, 2.85, 1.052), dark)       # doorway
	hatch = Node3D.new()                                                            # hatch door
	hatch.name = "Hatch"
	hatch.position = Vector3(0.0, 3.275, 1.07)
	add_child(hatch)
	Role.box(hatch, Vector3(0.8, 0.85, 0.06), Vector3(0.0, -0.425, 0.0), steel)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Role.box(self, Vector3(0.36, 0.36, 0.36), Vector3(sx * 1.3, 3.0, sz * 0.9), steel)   # RCS quads

	# Dish antenna on top.
	Role.cyl(self, 0.03, 0.6, Vector3(0.4, 4.45, -0.3), steel)
	Role.cyl(self, 0.6, 0.18, Vector3(0.4, 4.8, -0.3), grey, Vector3(-25.0, 0.0, 0.0), 0.06)
	# Blinking beacon: "come here".
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(0.2, 1.0, 0.45)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(0.2, 1.0, 0.45)
	var bulb := SphereMesh.new()
	bulb.radius = 0.1
	bulb.height = 0.2
	_beacon = Role.mesh_at(self, bulb, Vector3(-0.8, 4.22, 0.5), _beacon_mat)

	# Four legs with footpads, and a ladder under the hatch.
	for i in 4:
		var a := deg_to_rad(45.0 + 90.0 * i)
		var top := Vector3(sin(a) * 1.5, 1.9, cos(a) * 1.5)
		var foot := Vector3(sin(a) * 3.1, 0.1, cos(a) * 3.1)
		_strut(top, foot, 0.07, steel)
		_strut(Vector3(sin(a) * 1.5, 1.1, cos(a) * 1.5), foot.lerp(top, 0.35), 0.045, steel)
		Role.cyl(self, 0.5, 0.1, Vector3(foot.x, 0.05, foot.z), pad_m)
	_ladder()

	# Camp props beside the hatch: the things the bay panel talks about, plus a solar panel and a lamp
	# tripod. They are separate nodes so the landing cutscene can pop them in one by one.
	cargo = Node3D.new()
	cargo.name = "Cargo"
	add_child(cargo)
	var orange := Role.mat(Color(0.9, 0.5, 0.15), 0.8)
	Role.box(cargo, Vector3(0.9, 0.7, 0.7), Vector3(-2.6, 0.35, 3.4), orange)                  # storage
	Role.box(cargo, Vector3(0.7, 0.5, 0.7), Vector3(-2.6, 0.95, 3.4), Role.mat(Color(0.85, 0.45, 0.12), 0.8))
	Role.box(cargo, Vector3(0.9, 0.6, 0.7), Vector3(-1.5, 0.3, 3.6), Role.mat(Color(0.3, 0.7, 0.35), 0.8))   # food
	Role.cyl(cargo, 0.32, 0.9, Vector3(2.0, 0.45, 3.4), Role.mat(Color(0.8, 0.82, 0.86), 0.4, 0.6))          # oxygen
	Role.cyl(cargo, 0.32, 0.9, Vector3(2.7, 0.45, 3.2), Role.mat(Color(0.8, 0.82, 0.86), 0.4, 0.6))
	Role.box(cargo, Vector3(1.3, 0.25, 0.5), Vector3(3.3, 0.125, 4.2), Role.mat(Color(0.55, 0.57, 0.6), 0.5, 0.6))   # materials
	_solar_panel(Vector3(4.8, 0.0, 1.2), steel)
	_lamp_tripod(Vector3(-4.2, 0.0, 1.8), steel)

	# Collision: descent stage and cabin (the camera's spring arm hits these too, which is wanted).
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.8
	cyl.height = 1.6
	var c1 := CollisionShape3D.new()
	c1.shape = cyl
	c1.position = Vector3(0.0, 1.6, 0.0)
	body.add_child(c1)
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 1.8, 2.1)
	var c2 := CollisionShape3D.new()
	c2.shape = box
	c2.position = Vector3(0.0, 3.25, 0.0)
	body.add_child(c2)


func _strut(a: Vector3, b: Vector3, radius: float, material: Material, parent: Node3D = null) -> void:
	var dir := b - a
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = dir.length()
	m.radial_segments = 8
	m.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), (a + b) * 0.5)
	(parent if parent != null else self).add_child(mi)


## Ladder from the hatch down to the ground: two rails and rungs, hinged at the hatch so it can extend.
func _ladder() -> void:
	var steel := Role.mat(Color(0.5, 0.52, 0.56), 0.45, 0.7)
	var top := Vector3(0.0, 2.45, 1.45)
	var foot := Vector3(0.0, 0.1, 2.3)
	ladder = Node3D.new()
	ladder.name = "Ladder"
	ladder.position = top
	add_child(ladder)
	var rel := foot - top
	for sx in [-0.22, 0.22]:
		_strut(Vector3(sx, 0.0, 0.0), rel + Vector3(sx, 0.0, 0.0), 0.03, steel, ladder)
	for r in 6:
		var p := Vector3.ZERO.lerp(rel, (r + 0.5) / 6.0)
		Role.box(ladder, Vector3(0.44, 0.04, 0.05), p, steel)


## Top and foot of the ladder in lander space (the cutscenes walk the crew down it).
static func ladder_top() -> Vector3:
	return Vector3(0.0, 2.45, 1.45)


static func ladder_foot() -> Vector3:
	return Vector3(0.0, 0.1, 2.3)


## Solar panel on a stand, tilted toward the sun side.
func _solar_panel(at: Vector3, steel: Material) -> void:
	var stand := Node3D.new()
	stand.name = "SolarPanel"
	stand.position = at
	cargo.add_child(stand)
	Role.cyl(stand, 0.05, 1.1, Vector3(0.0, 0.55, 0.0), steel)
	var cell := Role.mat(Color(0.1, 0.18, 0.4), 0.25, 0.5)
	Role.box(stand, Vector3(1.7, 0.06, 1.1), Vector3(0.0, 1.2, 0.0), cell, Vector3(-28.0, 20.0, 0.0))
	Role.box(stand, Vector3(1.78, 0.04, 1.18), Vector3(0.0, 1.17, 0.0), steel, Vector3(-28.0, 20.0, 0.0))


## A work-lamp on a tripod.
func _lamp_tripod(at: Vector3, steel: Material) -> void:
	var tri := Node3D.new()
	tri.name = "LampTripod"
	tri.position = at
	cargo.add_child(tri)
	for i in 3:
		var a := TAU * i / 3.0
		_strut(Vector3(0.0, 1.3, 0.0), Vector3(sin(a) * 0.55, 0.0, cos(a) * 0.55), 0.025, steel, tri)
	var lamp := Role.mat(Color(1.0, 0.95, 0.75), 0.3)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.92, 0.7)
	lamp.emission_energy_multiplier = 1.5
	Role.box(tri, Vector3(0.45, 0.3, 0.25), Vector3(0.0, 1.4, 0.0), steel)
	Role.box(tri, Vector3(0.38, 0.22, 0.04), Vector3(0.0, 1.4, -0.14), lamp)


# ---------------------------------------------------------------- cutscene hooks (intro.gd)
## 0 = closed, 1 = open (swings out and up, like an awning over the doorway).
func set_hatch(open: float) -> void:
	hatch.rotation_degrees.x = -125.0 * clampf(open, 0.0, 1.0)


## 0 = stowed, 1 = fully extended.
func set_ladder(extended: float) -> void:
	var e := clampf(extended, 0.0, 1.0)
	ladder.visible = e > 0.01
	ladder.scale = Vector3.ONE * maxf(e, 0.01)


## Pop the camp props in one by one: `progress` 0..1 over all of them, `each` = fraction each one takes.
func set_cargo_progress(progress: float, each := 0.18) -> void:
	var n := cargo.get_child_count()
	for i in n:
		var c := cargo.get_child(i) as Node3D
		var start := (1.0 - each) * float(i) / maxf(n - 1, 1)
		var k := clampf((progress - start) / each, 0.0, 1.0)
		# ease-out-back: overshoots a little, then settles
		var e := 1.0 + 2.70158 * pow(k - 1.0, 3.0) + 1.70158 * pow(k - 1.0, 2.0)
		c.scale = Vector3.ONE * maxf(e, 0.0001)
		c.visible = k > 0.0


## Engine fire from the four legs and the main bell. 0 = off, 1 = full burn. `time` makes it flicker.
func set_thrust(amount: float, time: float) -> void:
	thrust = clampf(amount, 0.0, 1.0)
	_engine_sound()
	if _flames.is_empty():
		_build_flames()
	for i in _flames.size():
		var f := _flames[i]
		var pair := i / 2
		var inner := i % 2 == 1
		f.visible = thrust > 0.01
		if not f.visible:
			continue
		var main_engine := pair == 4
		var length := (1.0 + 3.2 * thrust) if main_engine else (0.35 + 1.7 * thrust)
		length *= 1.0 + 0.10 * sin(time * 53.0 + pair * 1.7) + 0.06 * sin(time * 97.0 + pair * 0.9)
		if inner:
			length *= 0.62
		var width := (0.28 + 0.34 * thrust) if main_engine else (0.10 + 0.12 * thrust)
		if inner:
			width *= 0.55
		f.scale = Vector3(width, length, width)
		f.position.y = _flame_base[pair] - length * 0.5
	_flame_light.visible = thrust > 0.01
	_flame_light.light_energy = 6.0 * thrust * (1.0 + 0.12 * sin(time * 61.0))


## The engine roar follows the thrust: silent at 0, full at 1.
func _engine_sound() -> void:
	if not is_inside_tree():
		return
	if _engine_snd == null:
		_engine_snd = Sfx.loop("thruster_loop", self)
	if thrust > 0.02:
		_engine_snd.volume_db = linear_to_db(thrust) + 4.0
		_engine_snd.pitch_scale = 0.8 + 0.35 * thrust
		if not _engine_snd.playing:
			_engine_snd.play()
	elif _engine_snd.playing:
		_engine_snd.stop()


func _build_flames() -> void:
	var outer := StandardMaterial3D.new()
	outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer.albedo_color = Color(1.0, 0.42, 0.08, 0.7)
	outer.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inner := outer.duplicate() as StandardMaterial3D
	inner.albedo_color = Color(1.0, 0.92, 0.62, 0.9)
	var steel := Role.mat(Color(0.3, 0.32, 0.36), 0.4, 0.8)
	var spots: Array[Vector3] = []
	for i in 4:                                   # nozzles on the legs, pointing down
		var a := deg_to_rad(45.0 + 90.0 * i)
		spots.append(Vector3(sin(a) * 1.62, 1.55, cos(a) * 1.62))
	spots.append(Vector3(0.0, 0.34, 0.0))         # main engine
	for k in spots.size():
		if k < 4:
			Role.cyl(self, 0.05, 0.16, spots[k] + Vector3(0.0, 0.08, 0.0), steel, Vector3.ZERO, 0.11)
		_flame_base.append(spots[k].y)
		for layer in 2:
			var cone := CylinderMesh.new()
			cone.top_radius = 1.0                 # wide at the nozzle, a point at the tip
			cone.bottom_radius = 0.0
			cone.height = 1.0
			cone.radial_segments = 10
			cone.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = cone
			mi.material_override = outer if layer == 0 else inner
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(spots[k].x, spots[k].y - 0.5, spots[k].z)
			mi.visible = false
			add_child(mi)
			_flames.append(mi)
	_flame_light = OmniLight3D.new()
	_flame_light.position = Vector3(0.0, 0.4, 0.0)
	_flame_light.light_color = Color(1.0, 0.6, 0.25)
	_flame_light.omni_range = 16.0
	_flame_light.visible = false
	add_child(_flame_light)
