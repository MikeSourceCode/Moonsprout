class_name Goal
extends Node3D
## The final objective of the planets that have no dark-side gate: a landmark far from the lander (the ridge
## relay on Mars, the heart crystal, the aurora pylon). It sleeps until every beacon is repaired, then glows;
## whoever walks up to it finishes the stage. Joins "stage_goal" like DarkGate, so the HUD, the take-off offer
## and saves treat both the same way. Saved as "goal": {finished}.

const R := 60.0
const REACH := 4.0

var goal_name := "goal"
var color := Color(1.0, 0.6, 0.25)
var kind := "mast"
var active := false              # all beacons repaired
var finished := false

var _glow_mat: StandardMaterial3D
var _light: OmniLight3D
var _beam: MeshInstance3D
var _t := 0.0
var _check := 0.0


func save_key() -> String:
	return "goal"


func save_data() -> Dictionary:
	return {"finished": finished}


func load_data(d: Dictionary) -> void:
	finished = bool(d.get("finished", false))
	_refresh()


func setup(def: Dictionary) -> void:
	goal_name = str(def["name"])
	color = def["color"]
	kind = str(def["kind"])
	var s: Array = def["spot"]
	var lit := Vector3(0.0, 0.0, 1.0)
	var bearing := lit.rotated(Vector3.UP, float(s[0]))
	var a := float(s[1]) / 60.0
	var dir := (Vector3.UP * cos(a) + bearing * sin(a)).normalized()
	name = "Goal"
	_build(dir)


func _ready() -> void:
	add_to_group("saveable")
	add_to_group("stage_goal")


func status_text() -> String:
	if finished:
		return "The %s is online. Return to the lander." % goal_name
	if active:
		return "Walk to the %s" % goal_name
	return "The %s wakes when all beacons are online" % goal_name


func _build(dir: Vector3) -> void:
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = color.darkened(0.3)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = color
	_glow_mat.emission_energy_multiplier = 0.15
	_glow_mat.roughness = 0.3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.3, 0.3, 0.34)
	dark.roughness = 0.6
	dark.metallic = 0.5
	var root := Node3D.new()
	add_child(root)
	match kind:
		"crystal":
			for i in 5:
				var c := _mesh(CylinderMesh.new(), root)
				var cm := c.mesh as CylinderMesh
				cm.top_radius = 0.0
				cm.bottom_radius = 0.9 - 0.12 * i
				cm.height = 6.0 - 0.7 * i
				cm.radial_segments = 6
				c.material_override = _glow_mat
				var ang := TAU * i / 5.0
				c.position = Vector3(cos(ang), 0.0, sin(ang)) * (1.1 if i > 0 else 0.0) + Vector3(0, cm.height * 0.5, 0)
				c.rotation = Vector3(sin(ang) * 0.35, 0.0, -cos(ang) * 0.35) * (1.0 if i > 0 else 0.0)
		"spire":
			var base := _mesh(CylinderMesh.new(), root)
			(base.mesh as CylinderMesh).top_radius = 0.5
			(base.mesh as CylinderMesh).bottom_radius = 1.6
			(base.mesh as CylinderMesh).height = 1.2
			base.material_override = dark
			base.position.y = 0.6
			var spike := _mesh(CylinderMesh.new(), root)
			(spike.mesh as CylinderMesh).top_radius = 0.0
			(spike.mesh as CylinderMesh).bottom_radius = 0.7
			(spike.mesh as CylinderMesh).height = 9.0
			(spike.mesh as CylinderMesh).radial_segments = 5
			spike.material_override = _glow_mat
			spike.position.y = 5.7
		_:                                                   # "mast": a lattice mast with a dish
			var mast := _mesh(CylinderMesh.new(), root)
			(mast.mesh as CylinderMesh).top_radius = 0.18
			(mast.mesh as CylinderMesh).bottom_radius = 0.4
			(mast.mesh as CylinderMesh).height = 8.0
			mast.material_override = dark
			mast.position.y = 4.0
			var dish := _mesh(SphereMesh.new(), root)
			(dish.mesh as SphereMesh).radius = 1.4
			(dish.mesh as SphereMesh).height = 1.4
			(dish.mesh as SphereMesh).is_hemisphere = true
			dish.material_override = dark
			dish.position = Vector3(0.0, 8.2, 0.0)
			dish.rotation_degrees = Vector3(35.0, 0.0, 0.0)
			var lamp := _mesh(SphereMesh.new(), root)
			(lamp.mesh as SphereMesh).radius = 0.35
			(lamp.mesh as SphereMesh).height = 0.7
			lamp.material_override = _glow_mat
			lamp.position = Vector3(0.0, 8.6, 0.0)
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.light_energy = 0.0
	_light.omni_range = 18.0
	_light.position.y = 5.0
	root.add_child(_light)
	# a thin beam to the sky, visible from across the planet once it is awake
	var bm := CylinderMesh.new()
	bm.top_radius = 0.12
	bm.bottom_radius = 0.12
	bm.height = 120.0
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.albedo_color = Color(color.r, color.g, color.b, 0.35)
	_beam = _mesh(bm, root)
	_beam.material_override = beam_mat
	_beam.position.y = 60.0
	_beam.visible = false
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# stand on the ground, up = away from the centre
	var up := dir
	var fwd := SphereWalker.any_tangent(up)
	transform = Transform3D(Basis(fwd.cross(up), up, -fwd), dir * (R - 0.05))
	_refresh()


func _mesh(m: Mesh, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	parent.add_child(mi)
	return mi


func _process(delta: float) -> void:
	_t += delta
	_check -= delta
	if _check <= 0.0:
		_check = 0.3
		var all := true
		var any := false
		for b in get_tree().get_nodes_in_group("beacons"):
			any = true
			if not b.fixed:
				all = false
		var was := active
		active = any and all
		if active != was:
			_refresh()
		if active and not finished:
			for a in get_tree().get_nodes_in_group("astronauts"):
				if (a as Node3D).global_position.distance_to(global_position + global_transform.basis.y * 1.0) < REACH + 2.0:
					_finish()
					break
	if active and _light != null:
		_light.light_energy = 1.6 + 0.4 * sin(_t * 3.0)
		_glow_mat.emission_energy_multiplier = 1.2 + 0.4 * sin(_t * 3.0)


func _finish() -> void:
	finished = true
	Gamepad.rumble(0.5, 0.7, 0.6)
	Sfx.play("gate_open", self, global_position, 3.0, 1.0, 0.0)
	get_tree().call_group("hud", "show_toast", "The %s is online! Return to the lander." % goal_name)
	_refresh()


func _refresh() -> void:
	if _beam == null:
		return
	_beam.visible = active
	_light.light_energy = 1.6 if active else 0.0
	_glow_mat.emission_energy_multiplier = 1.2 if active else 0.15
