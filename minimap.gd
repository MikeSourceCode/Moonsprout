class_name Minimap
extends Control
## A round radar in the corner. The lead is the arrow in the middle and "up" on the map is where the camera
## looks. It shows the lander (base), the other crew, drones and rovers, beacons, the stage goal and a boss.
## Distances are measured along the round surface, so it works anywhere on the planet; things farther than
## RANGE sit on the rim as a dimmer dot so you always know which way to go.
##
## Set `player` and `camera_rig`; it finds everything else by group.

const RANGE := 50.0                  # metres from the middle to the rim
const RADIUS := 62.0                 # pixels
const PLANET_R := 60.0

var player: Astronaut
var camera_rig: Node
var _clock := 0.0

## What was drawn on the last redraw: Array of {kind, pos (Vector2 from the centre), far (bool)}. Tests read it.
var dots: Array = []


func _ready() -> void:
	custom_minimum_size = Vector2.ONE * (RADIUS * 2.0 + 8.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("minimap")


func _process(delta: float) -> void:
	_clock += delta
	_collect()
	queue_redraw()


## Where `world_pos` is on the map: x to the right, y down (forward is up), in map metres, or null.
func map_offset(world_pos: Vector3) -> Variant:
	if player == null or not is_instance_valid(player):
		return null
	var up := player.global_position.normalized()
	var fwd := Vector3.ZERO
	if camera_rig != null:
		fwd = SphereWalker.tangent(camera_rig.get_heading(), up)
	if fwd == Vector3.ZERO:
		fwd = SphereWalker.tangent(player.heading, up)
	if fwd == Vector3.ZERO:
		fwd = SphereWalker.any_tangent(up)
	var right := fwd.cross(up)
	var p := world_pos.normalized()
	var ang := acos(clampf(up.dot(p), -1.0, 1.0))                # angle round the planet
	var dir := SphereWalker.tangent(p, up)                       # which way along the ground
	if dir == Vector3.ZERO:
		return Vector2.ZERO
	var d := ang * PLANET_R
	return Vector2(dir.dot(right), -dir.dot(fwd)) * d


func _add(kind: String, world_pos: Vector3, extra := {}) -> void:
	var off: Variant = map_offset(world_pos)
	if off == null:
		return
	var v: Vector2 = off
	var far := v.length() > RANGE
	if far:
		v = v.normalized() * RANGE
	var e := {"kind": kind, "pos": v * (RADIUS / RANGE), "far": far}
	e.merge(extra)
	dots.append(e)


func _collect() -> void:
	dots.clear()
	if player == null or not is_instance_valid(player):
		return
	var tree := get_tree()
	for n in tree.get_nodes_in_group("lander"):
		_add("base", (n as Node3D).global_position)
	for n in tree.get_nodes_in_group("stage_goal"):
		_add("goal", (n as Node3D).global_position)
	for n in tree.get_nodes_in_group("beacons"):
		_add("beacon_done" if n.fixed else "beacon", (n as Node3D).global_position)
	for n in tree.get_nodes_in_group("boss"):
		_add("boss", (n as Node3D).global_position)
	for n in tree.get_nodes_in_group("drones"):
		if n.has_method("is_hostile") and n.is_hostile():
			_add("enemy", (n as Node3D).global_position)
		else:
			_add("drone", (n as Node3D).global_position)
	for n in tree.get_nodes_in_group("astronauts"):
		if n != player:
			_add("crew", (n as Node3D).global_position, {"color": n.role.accent})


func _draw() -> void:
	var c := Vector2.ONE * (RADIUS + 4.0)
	draw_circle(c, RADIUS + 3.0, Color(0.02, 0.04, 0.08, 0.72))
	draw_arc(c, RADIUS + 3.0, 0.0, TAU, 64, Color(1, 1, 1, 0.55), 2.0)
	draw_arc(c, RADIUS * 0.5, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 1.0)
	draw_line(c + Vector2(-RADIUS, 0), c + Vector2(RADIUS, 0), Color(1, 1, 1, 0.08), 1.0)
	draw_line(c + Vector2(0, -RADIUS), c + Vector2(0, RADIUS), Color(1, 1, 1, 0.08), 1.0)
	# far things first (so near ones sit on top), bosses and goals last
	var order := ["beacon_done", "drone", "enemy", "beacon", "crew", "base", "goal", "boss"]
	for kind in order:
		for e in dots:
			if e["kind"] != kind:
				continue
			_draw_dot(c + (e["pos"] as Vector2), kind, e["far"], e.get("color", Color.WHITE))
	# the lead: an arrow pointing up the map (where the camera looks)
	var me := PackedVector2Array([c + Vector2(0, -9), c + Vector2(6.5, 7), c + Vector2(0, 3), c + Vector2(-6.5, 7)])
	draw_colored_polygon(me, Color(1, 1, 1))
	draw_polyline(PackedVector2Array([me[0], me[1], me[2], me[3], me[0]]), Color(0.1, 0.1, 0.1), 1.5)


func _draw_dot(p: Vector2, kind: String, far: bool, col: Color) -> void:
	var a := 0.45 if far else 1.0
	match kind:
		"base":
			draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(0.85, 0.88, 0.95, a))
			draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(0.1, 0.1, 0.1, a), false, 1.5)
		"beacon":
			draw_circle(p, 5.5, Color(1.0, 0.85, 0.15, a))
			draw_arc(p, 5.5, 0, TAU, 16, Color(0.2, 0.15, 0.0, a), 1.5)
		"beacon_done":
			draw_circle(p, 4.0, Color(0.4, 0.85, 0.4, 0.8 * a))
		"goal":
			var pulse := 1.0 + 0.2 * sin(_clock * 4.0)
			draw_circle(p, 6.5 * pulse, Color(0.75, 0.4, 1.0, a))
			draw_arc(p, 6.5 * pulse, 0, TAU, 20, Color(1, 1, 1, a), 1.5)
		"boss":
			var pulse2 := 1.0 + 0.25 * sin(_clock * 6.0)
			draw_circle(p, 9.0 * pulse2, Color(0.9, 0.1, 0.1, a))
			draw_arc(p, 9.0 * pulse2, 0, TAU, 20, Color(1, 0.85, 0.2, a), 2.0)
		"enemy":
			draw_circle(p, 3.5, Color(1.0, 0.25, 0.2, a))
		"drone":
			draw_circle(p, 3.0, Color(1.0, 0.65, 0.2, a))
		"crew":
			draw_circle(p, 4.5, Color(col.r, col.g, col.b, a))
			draw_arc(p, 4.5, 0, TAU, 14, Color(1, 1, 1, a), 1.2)
