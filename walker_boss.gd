class_name WalkerBoss
extends Node3D
## The Moon Stomper: a four-legged walking tank (think of a big toy AT-AT) and the moon's final boss.
## It drops out of the sky, then stomps after the crew. Two attacks, both easy to read:
##   * a slow glowing bolt from its head cannon (the same bolt as the red rovers: jump it), after a red-eye warning;
##   * a stomp: one leg lifts and the ground shakes. Anyone within STOMP_RADIUS of its feet and standing on
##     the ground loses a heart, so jump when it comes down.
## Its weak spot is the glowing power core slung under the belly. Every hit counts, the claw too, and ground
## pounds shake it. Lives in groups "hittable" and "boss"; BossFight owns it and saves its health.

signal defeated

const R := 60.0
const MAX_HP := 20.0
const SPEED := 2.2
const FALL_FROM := 45.0
const SHOT_EVERY := 3.4
const SHOT_WARN := 0.6
const STOMP_EVERY := 5.0
const STOMP_WARN := 0.8
const STOMP_RADIUS := 5.5
const CORE_HEIGHT := 3.4

var hp := MAX_HP
var hit_radius := 2.6
var dead := false
var heading := Vector3.FORWARD
var altitude := 0.0          # above the ground while dropping in

var _vis: Node3D
var _legs: Array = []        # {hip, knee, phase}
var _eye_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _body_mats: Array[StandardMaterial3D] = []
var _head: Node3D
var _t := 0.0
var _walk := 0.0
var _flash := 0.0
var _shot_t := 2.0
var _stomp_t := 3.0
var _warn_shot := 0.0
var _warn_stomp := 0.0
var _lift := 0.0
var _landed := false
var _fall_v := 0.0


## Put a walker down at `dir` (a unit vector from the moon's centre). `drop` makes it fall in.
static func spawn(parent: Node, dir: Vector3, drop := true, health := MAX_HP) -> WalkerBoss:
	var b := WalkerBoss.new()
	b.hp = health
	b.altitude = FALL_FROM if drop else 0.0
	b._landed = not drop
	parent.add_child(b)
	b.global_position = dir.normalized() * (R + b.altitude + 0.2)
	b.heading = SphereWalker.any_tangent(dir.normalized())
	b._orient()
	return b


func up() -> Vector3:
	return global_position.normalized()


func hit_center() -> Vector3:
	return global_position + up() * CORE_HEIGHT


func is_guard() -> bool:
	return true


func _ready() -> void:
	add_to_group("hittable")
	add_to_group("boss")
	add_to_group("shockwave_listeners")
	_build()


# ---------------------------------------------------------------- looks
func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	else:
		_body_mats.append(m)
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build() -> void:
	_vis = Node3D.new()
	add_child(_vis)
	var grey := _mat(Color(0.62, 0.64, 0.7))
	var dark := _mat(Color(0.32, 0.34, 0.4))
	var red := _mat(Color(0.85, 0.2, 0.2))
	# body, plates and a stripe
	var body := Node3D.new()
	body.position.y = 5.6
	_vis.add_child(body)
	_box(body, Vector3(3.4, 1.9, 6.4), Vector3.ZERO, grey)
	_box(body, Vector3(3.0, 0.5, 5.6), Vector3(0, 1.1, 0), dark)
	_box(body, Vector3(3.5, 0.45, 1.4), Vector3(0, 0.2, 0.6), red)
	_box(body, Vector3(1.6, 0.9, 1.6), Vector3(0, -1.2, 0.0), dark)     # the cradle holding the core
	# neck and head
	_head = Node3D.new()
	_head.position = Vector3(0, 0.7, -3.5)
	body.add_child(_head)
	_box(_head, Vector3(1.0, 1.0, 1.4), Vector3(0, -0.2, 1.0), dark)
	_box(_head, Vector3(1.9, 1.5, 2.4), Vector3(0, 0.5, -0.6), grey)
	_eye_mat = _mat(Color(0.3, 1.0, 0.6), 2.0)
	_box(_head, Vector3(1.3, 0.3, 0.2), Vector3(0, 0.75, -1.85), _eye_mat)
	_box(_head, Vector3(0.35, 0.35, 1.5), Vector3(0.55, 0.0, -1.9), dark)    # the cannon
	_box(_head, Vector3(0.35, 0.35, 1.5), Vector3(-0.55, 0.0, -1.9), dark)
	# the power core, the weak spot
	_core_mat = _mat(Color(1.0, 0.55, 0.15), 2.5)
	var sph := SphereMesh.new()
	sph.radius = 0.8
	sph.height = 1.6
	sph.material = _core_mat
	var core := MeshInstance3D.new()
	core.mesh = sph
	core.position = Vector3(0, CORE_HEIGHT, 0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis.add_child(core)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 1.6
	light.omni_range = 9.0
	core.add_child(light)
	# four legs: thigh from the hip, shin from the knee, flat foot
	var i := 0
	for sx in [-1.0, 1.0]:
		for sz in [-2.3, 2.3]:
			var hip := Node3D.new()
			hip.position = Vector3(sx * 2.0, 5.2, sz)
			_vis.add_child(hip)
			_box(hip, Vector3(0.9, 2.7, 0.9), Vector3(sx * 0.15, -1.3, 0), dark)
			var knee := Node3D.new()
			knee.position = Vector3(sx * 0.3, -2.6, 0)
			hip.add_child(knee)
			_box(knee, Vector3(0.75, 2.6, 0.75), Vector3(0, -1.2, 0), grey)
			_box(knee, Vector3(1.5, 0.35, 2.0), Vector3(0, -2.5, -0.2), dark)
			_legs.append({"hip": hip, "knee": knee, "phase": PI * float(i % 2) if sx * sz > 0.0 else 0.0})
			i += 1


# ---------------------------------------------------------------- fighting
func take_hit(damage: float, _source: Node = null) -> void:
	if dead or damage <= 0.0 or not _landed:
		return
	hp -= damage
	_flash = 0.18
	Role.spark_burst(get_parent(), hit_center(), up(), Color(1.0, 0.8, 0.3))
	if hp <= 0.0:
		_die()


func on_shockwave(at: Vector3, radius: float) -> void:
	if not dead and _landed and global_position.distance_to(at) <= radius + 2.0:
		take_hit(2.0, null)


func _die() -> void:
	dead = true
	remove_from_group("hittable")
	remove_from_group("shockwave_listeners")
	Sfx.play("roar", self, global_position, 2.0, 0.7, 0.0)
	var tw := create_tween()
	for k in 6:
		tw.tween_callback(func() -> void:
			Role.spark_burst(get_parent(), global_position + up() * randf_range(1.0, 6.0) + _side() * randf_range(-2.0, 2.0), up(), Color(1.0, randf_range(0.4, 0.9), 0.2))
			Sfx.play("stomp", self, global_position, -4.0, randf_range(0.8, 1.3)))
		tw.tween_interval(0.3)
	tw.tween_property(_vis, "scale", Vector3(1.0, 0.05, 1.0), 0.6).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		Stud.burst(get_parent(), global_position, 24, 3)
		Stud.burst(get_parent(), global_position + _side() * 2.0, 16, 1)
		defeated.emit()
		remove_from_group("boss")
		queue_free())


func _side() -> Vector3:
	return up().cross(heading).normalized()


# ---------------------------------------------------------------- brain
func _nearest() -> Astronaut:
	var best: Astronaut = null
	var bd := 1e9
	for a in get_tree().get_nodes_in_group("astronauts"):
		var d := global_position.distance_to(a.global_position)
		if d < bd:
			bd = d
			best = a
	return best


func _orient() -> void:
	var u := up()
	heading = (heading - u * heading.dot(u)).normalized()
	var z := -heading
	global_transform = Transform3D(Basis(u.cross(z), u, z), global_position)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	var u := up()
	if not _landed:
		_fall_v += 14.0 * delta
		altitude = maxf(altitude - _fall_v * delta, 0.0)
		global_position = u * (R + altitude + 0.2)
		if altitude <= 0.0:
			_landed = true
			_land()
		_orient()
		return
	var target := _nearest()
	if target != null:
		var to := target.global_position - global_position
		var flat := to - u * to.dot(u)
		if flat.length() > 0.5:
			var want := flat.normalized()
			heading = heading.slerp(want, clampf(1.4 * delta, 0.0, 1.0)).normalized()
			var moving := _warn_stomp <= 0.0 and flat.length() > 6.0
			if moving:
				var step := heading * SPEED * delta
				global_position = (global_position + step).normalized() * (R + 0.2)
				_walk += delta * 3.0
	_orient()
	_animate(delta)
	# the cannon
	_shot_t -= delta
	if _shot_t <= SHOT_WARN and _warn_shot <= 0.0 and _shot_t > 0.0:
		_warn_shot = SHOT_WARN
	if _warn_shot > 0.0:
		_warn_shot -= delta
	if _shot_t <= 0.0:
		_shot_t = SHOT_EVERY
		_warn_shot = 0.0
		if target != null:
			RoverShot.fire(get_parent(), global_position + heading * 4.2, target.global_position, self)
			Sfx.play("claw_launch", self, global_position, 0.0, 0.5)
	# the stomp
	_stomp_t -= delta
	if _warn_stomp > 0.0:
		_warn_stomp -= delta
		_lift = lerpf(_lift, 1.0, clampf(8.0 * delta, 0.0, 1.0))
		if _warn_stomp <= 0.0:
			_stomp()
	else:
		_lift = lerpf(_lift, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		if _stomp_t <= 0.0 and target != null and global_position.distance_to(target.global_position) < STOMP_RADIUS + 3.0:
			_warn_stomp = STOMP_WARN
			_stomp_t = STOMP_EVERY
	# glow: the eye goes red as the cannon charges, everything flashes white when hit
	_flash = maxf(_flash - delta, 0.0)
	var charging := _warn_shot > 0.0 or _warn_stomp > 0.0
	_eye_mat.emission = Color(1.0, 0.15, 0.1) if charging else Color(0.3, 1.0, 0.6)
	_eye_mat.albedo_color = _eye_mat.emission
	_core_mat.emission_energy_multiplier = 2.2 + sin(_t * 5.0) * 0.8 + (3.0 if _flash > 0.0 else 0.0)
	for m in _body_mats:
		m.emission_enabled = _flash > 0.0
		m.emission = Color(1, 1, 1)
		m.emission_energy_multiplier = 0.8


func _animate(delta: float) -> void:
	var i := 0
	for leg in _legs:
		var s := sin(_walk + float(leg["phase"]))
		var hip: Node3D = leg["hip"]
		var knee: Node3D = leg["knee"]
		hip.rotation.x = s * 0.35
		knee.rotation.x = -maxf(s, 0.0) * 0.55 + 0.1
		if i == 0 and _lift > 0.0:                     # the front-left leg rises for the stomp
			hip.rotation.x = -0.9 * _lift
			knee.rotation.x = 0.7 * _lift
		i += 1
	_vis.position.y = absf(sin(_walk)) * 0.12


func _land() -> void:
	Sfx.play("stomp", self, global_position, 4.0, 0.6, 0.0)
	Sfx.play("roar", self, global_position, 2.0, 0.8, 0.0)
	_shake_all(0.6)
	Role.spark_burst(get_parent(), global_position, up(), Color(0.9, 0.9, 1.0))
	for a in get_tree().get_nodes_in_group("astronauts"):
		if a.global_position.distance_to(global_position) < 6.0:
			a.take_damage(1, global_position)


func _shake_all(amount: float) -> void:
	for rig in get_tree().get_nodes_in_group("camera_rig"):
		rig.shake(amount)


func _stomp() -> void:
	var foot: Vector3 = global_position + heading * 2.5 - _side() * 2.0
	Sfx.play("stomp", self, foot, 2.0, 0.9)
	Role.spark_burst(get_parent(), foot, up(), Color(0.85, 0.85, 0.95))
	_shake_all(0.4)
	for a in get_tree().get_nodes_in_group("astronauts"):
		var d: float = a.global_position.distance_to(foot)
		var height: float = (a.global_position - foot).dot(up())
		if d < STOMP_RADIUS and height < 0.9:
			a.take_damage(1, foot)
