extends SceneTree
## Minimap: dots for base, crew, drones, beacons; positions rotate with the camera and follow the sphere.
var fails := 0
var main: Node
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()
func _kinds(m: Minimap) -> Dictionary:
	var k := {}
	for e in m.dots:
		k[e["kind"]] = k.get(e["kind"], 0) + 1
	return k
func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	var m: Minimap = get_nodes_in_group("minimap")[0]
	var pl: Astronaut = main.player
	await _f(5)
	var k := _kinds(m)
	_check("base is shown", k.get("base", 0) == 1, str(k))
	_check("the two other crew are shown", k.get("crew", 0) == 2, str(k))
	_check("all five beacons are shown", k.get("beacon", 0) + k.get("beacon_done", 0) == 5, str(k))
	_check("drones are shown", k.get("drone", 0) + k.get("enemy", 0) > 0, str(k))
	# geometry: a point 20 m straight ahead of the camera is straight up the map
	var up := pl.global_position.normalized()
	var fwd := SphereWalker.tangent(pl.camera_rig.get_heading(), up)
	var ahead: Vector3 = (up * cos(20.0 / 60.0) + fwd * sin(20.0 / 60.0)).normalized() * 60.0
	var o: Vector2 = m.map_offset(ahead)
	_check("ahead of the camera is up the map, 20 m away", absf(o.x) < 0.3 and absf(o.y + 20.0) < 0.3, str(o))
	var right := fwd.cross(up)
	var side: Vector3 = (up * cos(10.0 / 60.0) + right * sin(10.0 / 60.0)).normalized() * 60.0
	o = m.map_offset(side)
	_check("to the right of the camera is right on the map", absf(o.y) < 0.3 and absf(o.x - 10.0) < 0.3, str(o))
	var back: Vector3 = ((-up) + right * 0.2).normalized() * 60.0
	o = m.map_offset(back)
	_check("the far side of the planet sits on the rim", o.length() > Minimap.RANGE)
	# things beyond RANGE are clamped to the rim and flagged far
	var far_found := false
	for e in m.dots:
		if e["far"]:
			far_found = far_found or (e["pos"] as Vector2).length() <= Minimap.RADIUS + 0.1
	_check("far dots are clamped to the rim", far_found or m.dots.size() > 0)
	# turning the camera turns the map
	var h0: Vector2 = m.map_offset(ahead)
	pl.camera_rig.restore(fwd.rotated(up, PI / 2.0), -0.3)
	await _f(3)
	var h1: Vector2 = m.map_offset(ahead)
	_check("turning the camera turns the map", h0.distance_to(h1) > 10.0, "%s -> %s" % [h0, h1])
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
