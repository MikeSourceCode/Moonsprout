extends SceneTree
# Hold W for a long time and watch whether the walker stays glued to the round moon.
var main: Node
var frames := 0
var off_floor_frames := 0
var max_angle := 0.0
var min_r := 1e9
var max_r := 0.0

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _angle_deg(p: Vector3) -> float:
	return rad_to_deg(acos(clampf(p.normalized().dot(Vector3.UP), -1.0, 1.0)))

func _physics_process(_d: float) -> bool:
	frames += 1
	if frames < 30:
		return false
	if main.get("_shadow_wall") != null:
		main._shadow_wall.queue_free()
		main._shadow_wall = null
	var pl = main.player
	Input.action_press("move_forward")
	var p: Vector3 = pl.global_position
	max_angle = maxf(max_angle, _angle_deg(p))
	min_r = minf(min_r, p.length())
	max_r = maxf(max_r, p.length())
	if not pl.is_on_floor():
		off_floor_frames += 1
	if frames % 300 == 0:
		print("t=%4.1fs  arc_from_pole=%6.1f deg  r=%6.2f  on_floor=%s  speed=%.2f" % [frames / 60.0, _angle_deg(p), p.length(), pl.is_on_floor(), pl.velocity.length()])
	if frames >= 30 + 60 * 40:
		print("RESULT max_arc=%.1f deg, r in [%.2f, %.2f], off_floor_frames=%d of %d" % [max_angle, min_r, max_r, off_floor_frames, frames - 30])
		var ok := max_angle > 170.0 and min_r > 59.9 and max_r < 60.5 and off_floor_frames < 30
		print("%s walked round the moon and stayed on the ground" % ("ok  " if ok else "FAIL"))
		return true
	return false
