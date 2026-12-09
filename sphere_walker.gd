class_name SphereWalker
extends CharacterBody3D
## Shared base of Player and Companion: an astronaut that walks on a small round moon.
##  - the body is kept upright on the surface by turning it the shortest way (no pole flip)
##  - physics runs at a fixed 60 Hz, but the VISIBLE model is interpolated between the last two
##    physics states every rendered frame. That is what removes the jitter on 90/120/144 Hz
##    screens and in fullscreen.

var moon_center := Vector3.ZERO
var model: AstronautModel
var facing := 0.0                  # model heading (rad) around the surface normal, relative to the body basis

# Filled in by the subclass every physics step, consumed by the model every rendered frame.
var pose_speed := 0.0              # 1 = walk speed, 1.8 = full run
var pose_air := false
var pose_duck := 0.0

var _prev_xf := Transform3D.IDENTITY
var _curr_xf := Transform3D.IDENTITY
var _dust: GPUParticles3D

func _setup_model(accent: Color, hair: Color) -> void:
	model = AstronautModel.new()
	model.top_level = true         # positioned by _process from the interpolated transform
	add_child(model)
	model.build(accent, hair)
	_prev_xf = global_transform
	_curr_xf = global_transform
	_place_model()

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
	_update_physics(delta)
	_curr_xf = global_transform

func _update_physics(delta: float) -> void:
	# override in subclass
	pass

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var interp := Engine.get_physics_interpolation_fraction()
	var xf = _prev_xf.interpolate_with(_curr_xf, interp)
	_place_model(xf, delta)

func _place_model(xf: Transform3D = Transform3D.IDENTITY, delta: float = 0.0) -> void:
	if xf == Transform3D.IDENTITY:
		xf = global_transform
	var up = (xf.origin - moon_center).normalized()
	if up == Vector3.ZERO:
		up = Vector3.UP
	# Build a basis with up as Y, and the model's facing direction as forward
	var forward = Vector3(sin(facing), 0.0, cos(facing))
	forward -= up * forward.dot(up)
	if forward.length() < 0.001:
		forward = -xf.basis.z
	forward = forward.normalized()
	var right = up.cross(forward).normalized()
	forward = right.cross(up)
	model.global_transform = Transform3D(Basis(right, up, forward), xf.origin)
	model.set_pose(pose_speed, pose_air, pose_duck, delta)