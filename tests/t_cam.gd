extends SceneTree
# For several camera yaws and several spots on the moon: does W/A/S/D move the walker
# relative to where the CAMERA is actually looking?
var main: Node
var fails := 0
var checks := 0

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _tangent(v: Vector3, up: Vector3) -> Vector3:
	return (v - up * v.dot(up)).normalized()

func _run() -> void:
	await _frames(5)
	# take the invisible shadow wall out of the picture: it is not what this test is about
	if main.get("_shadow_wall") != null:
		main._shadow_wall.queue_free()
		main._shadow_wall = null
	for d in get_nodes_in_group("drones"):          # this test is about steering, not fighting
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners"); d.queue_free()
	var pl = main.player
	var rig = main.cam_rig
	var spots := {
		"pole": Vector3(0, 1, 0).normalized(),
		"side": Vector3(0.9, 0.35, 0.1).normalized(),
		"far":  Vector3(-0.3, -0.2, 0.95).normalized(),
	}
	var keys := {"W": "move_forward", "S": "move_back", "A": "move_left", "D": "move_right"}
	for spot in spots:
		for yaw_deg in [0.0, 90.0, 180.0, 270.0]:
			for k in keys:
				var up: Vector3 = spots[spot]
				pl.global_position = up * 60.02
				pl.velocity = Vector3.ZERO
				rig.set("_yaw", deg_to_rad(yaw_deg))
				await _frames(45)               # let body and camera settle
				var cb: Basis = rig.camera.global_transform.basis
				var up_now: Vector3 = (pl.global_position - pl.moon_center).normalized()
				var fwd := _tangent(-cb.z, up_now)
				var right := fwd.cross(up_now).normalized()
				var want := {"W": fwd, "S": -fwd, "A": -right, "D": right}[k] as Vector3
				var p0: Vector3 = pl.global_position
				Input.action_press(keys[k])
				await _frames(24)
				Input.action_release(keys[k])
				var moved := _tangent(pl.global_position - p0, up_now)
				var err := rad_to_deg(moved.angle_to(want))
				var dist: float = (pl.global_position - p0).length()
				checks += 1
				var ok: bool = err < 12.0 and dist > 0.5
				if not ok:
					fails += 1
				if not ok or (spot == "pole" and yaw_deg == 0.0):
					print("%s spot=%-4s yaw=%3d key=%s  angle_error=%6.1f deg  moved=%.2f m" % ["ok  " if ok else "FAIL", spot, int(yaw_deg), k, err, dist])
				await _frames(20)
	print("RESULT %d of %d direction checks failed" % [fails, checks])
	quit()
