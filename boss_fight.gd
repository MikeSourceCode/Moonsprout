class_name BossFight
extends Node3D
## The moon's final objective (it replaced the dark-side gate). When the last beacon comes online the Moon Stomper
## (WalkerBoss) drops in about SPAWN_DISTANCE from the lander. Beating it finishes the stage; then the crew
## return to the lander. Joins "stage_goal" like Goal and DarkGate, so the HUD, take-off and saves treat it alike.
## Also owns the boss music: a beat loop that fades in over the normal music as the crew get near the walker.
## Saved as "boss": {spawned, finished, hp, dir}.

const SPAWN_DISTANCE := 50.0
const MUSIC_FAR := 75.0
const MUSIC_NEAR := 22.0
const MUSIC_QUIET := -40.0
const MUSIC_LOUD := -6.0
const CHECK_EVERY := 0.5

var goal_name := "Moon Stomper"
var spawned := false
var finished := false
var boss: WalkerBoss = null
var music_db := MUSIC_QUIET            # where the beat layer is now (for tests)

var _dir := Vector3.ZERO
var _hp := WalkerBoss.MAX_HP
var _music: AudioStreamPlayer
var _check := 0.0


func save_key() -> String:
	return "boss"


func save_data() -> Dictionary:
	var hp := boss.hp if boss != null and is_instance_valid(boss) else _hp
	return {"spawned": spawned, "finished": finished, "hp": hp, "dir": [_dir.x, _dir.y, _dir.z]}


func load_data(d: Dictionary) -> void:
	finished = bool(d.get("finished", false))
	spawned = bool(d.get("spawned", false))
	_hp = float(d.get("hp", WalkerBoss.MAX_HP))
	var a: Array = d.get("dir", [0, 0, 0])
	_dir = Vector3(float(a[0]), float(a[1]), float(a[2]))
	if boss != null and is_instance_valid(boss):
		boss.queue_free()
		boss = null
	if spawned and not finished and _dir != Vector3.ZERO:
		_spawn_boss(false)


func _ready() -> void:
	name = "BossFight"
	add_to_group("saveable")
	add_to_group("stage_goal")
	_music = AudioStreamPlayer.new()
	var s := Sfx.stream("boss_beats")
	if s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.data.size() / 2)
		s = w
	_music.stream = s
	_music.bus = GameSettings.MUSIC_BUS
	_music.volume_db = MUSIC_QUIET
	_music.name = "BossMusic"
	add_child(_music)


func status_text() -> String:
	if finished:
		return "The %s is down! Return to the lander." % goal_name
	if spawned:
		return "Defeat the %s! Hit its glowing core." % goal_name
	return "Something big is coming when all beacons are online"


func _all_beacons_fixed() -> bool:
	var bs := get_tree().get_nodes_in_group("beacons")
	if bs.is_empty():
		return false
	for b in bs:
		if not b.fixed:
			return false
	return true


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_EVERY
		if not spawned and not finished and _all_beacons_fixed():
			summon()
	_update_music(delta)


## Make the boss appear now: about SPAWN_DISTANCE away from the lander, on the sunny side if it can.
func summon() -> void:
	if spawned:
		return
	var lander := get_tree().get_first_node_in_group("lander")
	var from: Vector3 = lander.global_position.normalized() if lander != null else Vector3.UP
	var side := SphereWalker.any_tangent(from)
	var ang := SPAWN_DISTANCE / 60.0
	_dir = (from * cos(ang) + side * sin(ang)).normalized()
	spawned = true
	_hp = WalkerBoss.MAX_HP
	_spawn_boss(true)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast("A Moon Stomper is landing! Hit the glowing core!")


func _spawn_boss(drop: bool) -> void:
	boss = WalkerBoss.spawn(get_parent(), _dir, drop, _hp)
	boss.defeated.connect(_on_defeated)


func _on_defeated() -> void:
	finished = true
	boss = null
	_hp = 0.0
	Sfx.play_ui("gate_open", self)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast("The Moon Stomper is down! Back to the lander!")


## 0 far away .. 1 right next to the boss.
func closeness() -> float:
	if boss == null or not is_instance_valid(boss) or boss.dead:
		return 0.0
	var best := 1e9
	for a in get_tree().get_nodes_in_group("astronauts"):
		best = minf(best, a.global_position.distance_to(boss.global_position))
	return clampf((MUSIC_FAR - best) / (MUSIC_FAR - MUSIC_NEAR), 0.0, 1.0)


func _update_music(delta: float) -> void:
	var want := lerpf(MUSIC_QUIET, MUSIC_LOUD, closeness())
	music_db = move_toward(music_db, want, 30.0 * delta)
	_music.volume_db = music_db
	if music_db > MUSIC_QUIET + 1.0:
		if not _music.playing:
			_music.play()
	elif _music.playing:
		_music.stop()
