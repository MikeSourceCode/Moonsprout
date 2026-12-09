class_name Footprints
extends Node3D
## Boot prints in the lunar dust. A fixed pool of flat quads is reused oldest-first
## and each print fades out, so the number of nodes never grows.

const MAX_PRINTS := 80
const LIFETIME := 25.0            # seconds until a print is gone
const FADE_TIME := 8.0            # the last seconds are a fade-out
const START_ALPHA := 0.4
const LIFT := 0.03                # metres above the ground (avoids z-fighting)
const PRINT_SIZE := Vector2(0.2, 0.4)

var _meshes: Array[MeshInstance3D] = []
var _mats: Array[StandardMaterial3D] = []
var _born: Array[float] = []
var _next := 0
var _clock := 0.0


func _ready() -> void:
	var plane := PlaneMesh.new()          # faces +Y, texture top (toe) points to -Z
	plane.size = PRINT_SIZE
	var tex := _print_texture()
	for i in MAX_PRINTS:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.0, 0.0, 0.0, START_ALPHA)   # black: darkens the dust below
		mat.albedo_texture = tex
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_meshes.append(mi)
		_mats.append(mat)
		_born.append(-1000.0)


## pos = ground position of the foot, yaw = heading (rotation about Y) of the walker.
## up = surface normal at the foot position (for spherical worlds).
func stamp(pos: Vector3, yaw: float, up: Vector3 = Vector3.UP) -> void:
	var mi := _meshes[_next]
	mi.global_position = pos + up * LIFT
	# Align plane to surface normal, then rotate around up by yaw
	var forward = Vector3(sin(yaw), 0.0, cos(yaw))
	forward -= up * forward.dot(up)
	forward = forward.normalized()
	var right = up.cross(forward).normalized()
	mi.global_transform = Transform3D(Basis(right, up, forward), mi.global_position)
	mi.visible = true
	_mats[_next].albedo_color.a = START_ALPHA
	_born[_next] = _clock
	_next = (_next + 1) % MAX_PRINTS


func _process(delta: float) -> void:
	_clock += delta
	for i in MAX_PRINTS:
		if not _meshes[i].visible:
			continue
		var age := _clock - _born[i]
		if age >= LIFETIME:
			_meshes[i].visible = false
		elif age > LIFETIME - FADE_TIME:
			_mats[i].albedo_color.a = START_ALPHA * (LIFETIME - age) / FADE_TIME


# A simple boot sole: rounded front, narrow waist, a gap, then the heel.
func _print_texture() -> ImageTexture:
	var w := 32
	var h := 64
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in h:
		for x in w:
			var u := (float(x) + 0.5) / w
			var v := (float(y) + 0.5) / h
			var sole := pow((u - 0.5) / 0.44, 2.0) + pow((v - 0.30) / 0.28, 2.0) <= 1.0
			var waist := absf(u - 0.5) <= 0.26 and v >= 0.30 and v <= 0.58
			var heel := pow((u - 0.5) / 0.34, 2.0) + pow((v - 0.80) / 0.17, 2.0) <= 1.0
			if sole or waist or heel:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))
	return ImageTexture.create_from_image(img)
