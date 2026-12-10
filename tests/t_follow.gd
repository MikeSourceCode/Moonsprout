extends SceneTree
var main: Node
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _run() -> void:
	await _f(30)
	var crew: Array = main.crew
	var start := crew.map(func(a): return a.global_position)
	Input.action_press("move_forward")
	await _f(60 * 5)
	Input.action_release("move_forward")
	for i in 3:
		var a = crew[i]
		print("RESULT %-9s lead=%s moved=%.1f m  following=%s  dist_to_lead=%.1f" % [a.role.title, a.is_lead, (a.global_position - start[i]).length(), a._following, a.global_position.distance_to(crew[0].global_position)])
	var good := true
	for i in 3:
		var a = crew[i]
		var moved: float = (a.global_position - start[i]).length()
		if moved < 5.0 or moved > 40.0: good = false
		if not a.is_lead and a.global_position.distance_to(crew[0].global_position) > 12.0: good = false
	print("%s lead walks and both followers keep up" % ("ok  " if good else "FAIL"))
	quit()
