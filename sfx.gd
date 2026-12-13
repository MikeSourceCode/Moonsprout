class_name Sfx
extends RefCounted
## Sound effects. The files are audio/sfx/<name>.wav, made by tools/make_sfx.py (or replaced by hand).
##
##   Sfx.play("axe_hit", ctx, pos)          a one-shot at a place in the world (3D, fades with distance)
##   Sfx.play_ui("pickup", ctx)             a one-shot with no position
##   var p := Sfx.loop("torch_loop", node)  a looping 3D player riding on `node`; you start/stop/fade it
##
## `ctx` is any node in the tree (it finds the scene). Everything goes to the SFX bus, whose volume and mute
## live in the pause menu settings. Tests read Sfx.played to see what was asked for.

const DIR := "res://audio/sfx/"
const MAX_DISTANCE := 90.0

static var played: Array[String] = []          # the last names played, newest last (for tests)
static var _cache: Dictionary = {}


static func stream(sfx_name: String) -> AudioStream:
	if not _cache.has(sfx_name):
		var path := DIR + sfx_name + ".wav"
		_cache[sfx_name] = load(path) if ResourceLoader.exists(path) else null
		if _cache[sfx_name] == null:
			push_warning("Sfx: missing sound %s" % path)
	return _cache[sfx_name]


static func _scene(ctx: Node) -> Node:
	var tree := ctx.get_tree()
	return tree.current_scene if tree.current_scene != null else tree.root


static func _log(sfx_name: String) -> void:
	played.append(sfx_name)
	if played.size() > 64:
		played.pop_front()


## A one-shot at `pos` (world space). `jitter` randomises the pitch a little so repeats do not sound canned.
static func play(sfx_name: String, ctx: Node, pos: Vector3, volume_db := 0.0, pitch := 1.0, jitter := 0.06) -> AudioStreamPlayer3D:
	_log(sfx_name)
	var s := stream(sfx_name)
	if s == null or ctx == null or not ctx.is_inside_tree():
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = GameSettings.SFX_BUS
	p.volume_db = volume_db
	p.pitch_scale = pitch * (1.0 + randf_range(-jitter, jitter))
	p.unit_size = 7.0
	p.max_distance = MAX_DISTANCE
	p.finished.connect(p.queue_free)
	_scene(ctx).add_child(p)
	p.global_position = pos
	p.play()
	return p


## A one-shot with no position (interface-like sounds).
static func play_ui(sfx_name: String, ctx: Node, volume_db := 0.0) -> AudioStreamPlayer:
	_log(sfx_name)
	var s := stream(sfx_name)
	if s == null or ctx == null or not ctx.is_inside_tree():
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = GameSettings.SFX_BUS
	p.volume_db = volume_db
	p.finished.connect(p.queue_free)
	_scene(ctx).add_child(p)
	p.play()
	return p


## A looping player parented to `parent` (it moves with it). Not playing yet: call play() / stop().
static func loop(sfx_name: String, parent: Node) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var s := stream(sfx_name)
	if s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / (2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1)
		p.stream = w
	p.bus = GameSettings.SFX_BUS
	p.unit_size = 8.0
	p.max_distance = MAX_DISTANCE
	parent.add_child(p)
	return p
