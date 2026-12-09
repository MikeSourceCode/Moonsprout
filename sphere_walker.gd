class_name SphereWalker
extends CharacterBody3D
## Shared base of Player and Companion: an astronaut that walks on a small round moon.
##  - Gravity points at moon_center. Every physics step _align_to_surface() turns the body (the
##    shortest way, so there is no pole flip) until its +Y is the surface normal, and tells the
##    engine through up_direction. CharacterBody3D decides "floor / wall / ceiling" from
##    up_direction (default: world +Y). Without it the ground counts as a WALL once you are more
##    than 45 degrees away from the north pole, and the walker slides off the side of the moon.
##  - The facing is a world-space tangent vector (`heading`), not an angle around world Y: an angle
##    around world Y has no meaning on the side of a sphere.
##  - physics runs at a fixed 60 Hz, but the VISIBLE model is interpolated between the last two
##    physics states every rendered frame. That is what removes the jitter on 90/120/144 Hz
##    screens and in fullscreen.

var moon_center := Vector3.ZERO
var model: AstronautModel
var heading := Vector3.ZERO        # unit vector along the ground that the model faces (world space)

# Filled in by the subclass every physics step, consumed by the model every rendered frame.
var pose_speed := 0.0              # 1 = walk speed, 1.8 = full run
var pose_air := false
var pose_duck := 0.0

var _prev_xf := Transform3D.IDENTITY
var _curr_xf := Transform3D.IDENTITY
var _prev_heading := Vector3.FORWARD
var _curr_heading := Vector3.FORWARD
var _dust: GPUParticles3D


# ---------------------------------------------------------------- surface maths
## Surface normal under this walker (gravity points the other way).
func get_up() -> Vector3:
	var u := global_position - moon_center
	if u.length_squared() < 0.0001:
		return Vector3.UP
	return u.normalized()


## v projected onto the ground plane whose normal is `up`, normalized. ZERO if v is parallel to up.
static func tangent(v: Vector3, up: Vector3) -> Vector3:
	var t := v - up * v.dot(up)
	if t.length_squared() < 0.000001:
		return Vector3.ZERO
	return t.normalized()


## Any unit vector along the ground (used when nothing better is known).
static func any_tangent(up: Vector3) -> Vector3:
	var t := tangent(Vector3.FORWARD, up)
	if t == Vector3.ZERO:
		t = tangent(Vector3.RIGHT, up)
	return t


## Call first thing in every physics step, before is_on_floor() / move_and_slide().
func _align_to_surface(up: Vector3) -> void:
	up_direction = up
	var cur := global_transform.basis.y
	if cur.dot(up) < 0.999999:
		var turned := Basis(Quaternion(cur, up)) * global_transform.basis      # shortest-arc rotation
		global_transform = Transform3D(turned.orthonormalized(), global_position)


## Turn `heading` toward `wanted` (any vector, it is flattened onto the ground first).
## rate = how fast, in 1/s: the same feel as the old lerp_angle(facing, target, rate * delta).
func _turn_heading(wanted: Vector3, up: Vector3, rate: float, delta: float) -> void:
	heading = tangent(heading, up)                   # the ground has curved away from it since last step
	if heading == Vector3.ZERO:
		heading = any_tangent(up)
	var w := tangent(wanted, up)
	if w == Vector3.ZERO:
		return
	var angle := heading.signed_angle_to(w, up)
	heading = heading.rotated(up, angle * minf(rate * delta, 1.0))


# ---------------------------------------------------------------- model and dust
func _setup_model(accent: Color, hair: Color) -> void:
	model = AstronautModel.new()
	model.top_level = true         # positioned by _process from the interpolated transform
	add_child(model)
	model.build(accent, hair)
	if heading == Vector3.ZERO:
		heading = any_tangent(get_up())
	_prev_xf = global_transform
	_curr_xf = global_transform
	_prev_heading = heading
	_curr_heading = heading
	_place_model(global_transform, heading, 0.0)


func _make_dust() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 80.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3(0.0, -1.5, 0.0)
	pm.damping_min = 0.8
	pm.damping_max = 1.6
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	var fade := Gradient.new()
	fade.set_color(0, Color(0.85, 0.85, 0.83, 0.6))
	fade.set_color(1, Color(0.85, 0.85, 0.83, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp

	var puff := SphereMesh.new()
	puff.radius = 0.08
	puff.height = 0.16
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	puff.material = mat

	var p := GPUParticles3D.new()
	p.amount = 16
	p.lifetime = 1.0
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.process_material = pm
	p.draw_pass_1 = puff
	p.position = Vector3(0.0, 0.08, 0.0)
	return p


func _puff() -> void:
	_dust.restart()


# --- interpolation for smooth rendering on high-refresh screens ---
func _physics_process(delta: float) -> void:
	_prev_xf = _curr_xf
	_prev_heading = _curr_heading
	_update_physics(delta)
	_curr_xf = global_transform
	_curr_heading = heading


func _update_physics(_delta: float) -> void:
	# override in subclass
	pass


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or model == null:
		return
	var f := Engine.get_physics_interpolation_fraction()
	var h := _prev_heading.slerp(_curr_heading, f)
	if h.length_squared() < 0.5:                 # slerp of two identical vectors can degenerate
		h = _curr_heading
	_place_model(_prev_xf.interpolate_with(_curr_xf, f), h, delta)


## Put the visible model on the ground at xf.origin, standing along the surface normal and facing `face`.
func _place_model(xf: Transform3D, face: Vector3, delta: float) -> void:
	var up := (xf.origin - moon_center).normalized()
	if up == Vector3.ZERO:
		up = Vector3.UP
	var fwd := tangent(face, up)
	if fwd == Vector3.ZERO:
		fwd = any_tangent(up)
	var right := fwd.cross(up).normalized()
	# The model faces -Z, so its +Z axis is "behind".
	model.global_transform = Transform3D(Basis(right, up, -fwd), xf.origin)
	model.set_pose(pose_speed, pose_air, pose_duck, delta)
