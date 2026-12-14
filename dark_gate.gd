class_name DarkGate
extends Node3D
## The dark-side gate. The shadow wall (main.gd) is made visible here as a glowing curtain hugging the
## ground along the day/night line. It opens for good when ALL beacons are repaired AND at least
## LIGHTS_NEEDED lit floodlights stand within LIGHT_RADIUS of the gate point. Once open, crossing the
## line (FINISH_DEPTH metres past it) completes the run.
## Saved as "gate": {open, finished}.

const R := 60.0
const LIGHTS_NEEDED := 2
const LIGHT_RADIUS := 40.0
const FINISH_DEPTH := 6.0
const CURTAIN_HEIGHT := 12.0
const CHECK_EVERY := 0.4

var wall: StaticBody3D
var sun_dir := Vector3(0.0, 0.0, -1.0)       # horizontal direction the light travels (toward the dark)
var wall_distance := 20.0                    # where the plane sits, from the moon's centre
var opened := false
var finished := false
var lights_near := 0
var beacons_fixed := 0

var _mat: ShaderMaterial
var _lamps: Array[StandardMaterial3D] = []
var _clock := 0.0
var _open_amount := 0.0


## Where the wall plane meets the ground on the way from the north pole into the dark.
func gate_point() -> Vector3:
	return sun_dir * wall_distance + Vector3.UP * sqrt(R * R - wall_distance * wall_distance)


## How far past the wall plane a position is (negative = still on the lit side).
func depth_of(p: Vector3) -> float:
	return p.dot(sun_dir) - wall_distance


func setup(wall_body: StaticBody3D, travel_dir: Vector3, distance: float) -> void:
	wall = wall_body
	sun_dir = Vector3(travel_dir.x, 0.0, travel_dir.z).normalized()
	wall_distance = distance


func _ready() -> void:
	add_to_group("saveable")
	add_to_group("dark_gate")
	add_to_group("stage_goal")            # the stage objective, whatever the planet (see goal.gd)
	_build_curtain()
	_build_pylons()


func _physics_process(delta: float) -> void:
	_clock += delta
	if _open_amount < 1.0 and opened:
		_open_amount = minf(_open_amount + delta / 3.0, 1.0)
		_apply_open_look()
	if _clock < CHECK_EVERY:
		return
	_clock = 0.0
	evaluate()


## One check of the conditions. Called a few times a second (and by tests).
func evaluate() -> void:
	beacons_fixed = 0
	for b in get_tree().get_nodes_in_group("beacons"):
		if b.fixed:
			beacons_fixed += 1
	var g := gate_point()
	lights_near = 0
	for f in get_tree().get_nodes_in_group("floodlights"):
		if f.global_position.distance_to(g) <= LIGHT_RADIUS:
			lights_near += 1
	if not opened and beacons_fixed >= Beacon.total() and lights_near >= LIGHTS_NEEDED:
		_open()
	if opened and not finished:
		for a in get_tree().get_nodes_in_group("astronauts"):
			if depth_of(a.global_position) >= FINISH_DEPTH:
				finished = true
				get_tree().call_group("hud", "show_toast", "You crossed into the dark side. The moon sprouts glow behind you.\nMISSION COMPLETE")
				break


func _open() -> void:
	opened = true
	_open_amount = 0.0
	if wall != null:
		wall.collision_layer = 0
	Gamepad.rumble(0.5, 0.7, 0.6)
	Sfx.play("gate_open", self, global_position, 3.0, 1.0, 0.0)
	get_tree().call_group("hud", "show_toast", "The dark-side gate is open!")


## For the HUD: one line about the gate.
func status_text() -> String:
	if finished:
		return "Dark side reached. Mission complete!"
	if opened:
		return "Gate OPEN - walk into the dark"
	var line := "Gate sealed: beacons %d/%d, floodlights lit near gate %d/%d" % [beacons_fixed, Beacon.total(), lights_near, LIGHTS_NEEDED]
	if lights_near < LIGHTS_NEEDED:
		line += "\nEngineer: build floodlights (build mode) within %d m of the glowing gate pylons" % int(LIGHT_RADIUS)
	return line


func _apply_open_look() -> void:
	if _mat != null:
		_mat.set_shader_parameter("open", _open_amount)
		_mat.set_shader_parameter("tint", Color(1.0, 0.35, 0.25).lerp(Color(0.3, 1.0, 0.7), _open_amount))
	for m in _lamps:
		m.albedo_color = Color(1.0, 0.3, 0.2).lerp(Color(0.3, 1.0, 0.5), _open_amount)
		m.emission = m.albedo_color
	if _open_amount >= 1.0 and _mat != null and _curtain != null:
		_curtain.visible = false


var _curtain: MeshInstance3D


# A band along the circle where the wall plane cuts the moon, as tall as CURTAIN_HEIGHT.
func _build_curtain() -> void:
	var rc := sqrt(R * R - wall_distance * wall_distance)
	var centre := sun_dir * wall_distance
	var side := sun_dir.cross(Vector3.UP).normalized()
	var steps := 128
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps:
		var a0 := TAU * float(i) / steps
		var a1 := TAU * float(i + 1) / steps
		var p0 := centre + (Vector3.UP * cos(a0) + side * sin(a0)) * rc
		var p1 := centre + (Vector3.UP * cos(a1) + side * sin(a1)) * rc
		var q0 := p0 + p0.normalized() * CURTAIN_HEIGHT
		var q1 := p1 + p1.normalized() * CURTAIN_HEIGHT
		var u0 := a0 * rc * 0.25
		var u1 := a1 * rc * 0.25
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p1)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(q1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(q1)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(q0)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.25, 1.0);
uniform float open = 0.0;
varying vec2 uv_v;
void vertex() { uv_v = UV; }
void fragment() {
	float band = 0.5 + 0.5 * sin(uv_v.x * 6.0 - TIME * 1.4);
	float fade = pow(1.0 - uv_v.y, 1.5);
	ALBEDO = tint.rgb * (0.8 + 0.8 * band);
	ALPHA = (0.10 + 0.30 * band) * fade * (1.0 - open);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_curtain = MeshInstance3D.new()
	_curtain.mesh = st.commit()
	_curtain.material_override = _mat
	_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_curtain.extra_cull_margin = 200.0
	add_child(_curtain)


# Two pylons marking the gate point, with lamps that turn green when it opens.
func _build_pylons() -> void:
	var g := gate_point()
	var up := g.normalized()
	var side := sun_dir.cross(Vector3.UP).normalized()
	var steel := Role.mat(Color(0.2, 0.22, 0.26), 0.5, 0.3)
	for s in [-1.0, 1.0]:
		var base: Vector3 = (g + side * s * 5.0).normalized() * R
		var holder := Node3D.new()
		add_child(holder)
		holder.transform = Transform3D(Basis(side, up, -side.cross(up)).orthonormalized(), base)
		Role.cyl(holder, 0.35, 7.0, Vector3(0.0, 3.5, 0.0), steel, Vector3.ZERO, 0.22)
		var lamp := Role.mat(Color(1.0, 0.3, 0.2), 0.3)
		lamp.emission_enabled = true
		lamp.emission = Color(1.0, 0.3, 0.2)
		lamp.emission_energy_multiplier = 3.5
		_lamps.append(lamp)
		var ball := SphereMesh.new()
		ball.radius = 0.4
		ball.height = 0.8
		Role.mesh_at(holder, ball, Vector3(0.0, 7.3, 0.0), lamp)


func save_key() -> String:
	return "gate"


func save_data() -> Dictionary:
	return {"open": opened, "finished": finished}


func load_data(d: Dictionary) -> void:
	opened = bool(d.get("open", false))
	finished = bool(d.get("finished", false))
	if wall != null:
		wall.collision_layer = 0 if opened else (1 << 3)
	_open_amount = 1.0 if opened else 0.0
	if _curtain != null:
		_curtain.visible = not opened
	_apply_open_look()
