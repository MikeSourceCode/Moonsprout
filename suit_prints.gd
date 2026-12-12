class_name SuitPrints
extends RefCounted
## The printed details on the crew, drawn in code like the pad-printing on a toy minifigure:
## the chest control panel, the face (eyes, brows, mouth) and the shoulder patch.
## Everything is drawn at 2x and scaled down, so the edges are smooth. Results are cached.

const SS := 2                       # supersampling

static var _cache: Dictionary = {}


# ---------------------------------------------------------------- the chest panel
## A little control panel: indicator lights, a screen with a heartbeat line, a key pad and buttons.
## `accent` colours the big round button and the first indicator.
static func chest_panel(accent: Color) -> ImageTexture:
	var key := "chest%s" % accent
	if _cache.has(key):
		return _cache[key]
	var w := 256
	var h := 224
	var img := _canvas(w, h)
	var edge := Color(0.18, 0.2, 0.24)
	_rrect(img, 0, 0, w, h, 14, Color(0.9, 0.91, 0.93))                       # light plate
	_rrect(img, 3, 3, w - 3, h - 3, 12, Color(0.96, 0.96, 0.97))
	# indicator lights
	_rrect(img, 96, 14, 126, 30, 4, accent)
	_rrect(img, 130, 14, 160, 30, 4, Color(0.2, 0.45, 0.95))
	_rrect_outline(img, 96, 14, 126, 30, 4, 1.5, edge)
	_rrect_outline(img, 130, 14, 160, 30, 4, 1.5, edge)
	# screen with a heartbeat line
	_rrect(img, 18, 44, 142, 118, 8, Color(0.1, 0.12, 0.14))
	_rrect(img, 22, 48, 138, 114, 6, Color(0.1, 0.42, 0.48))
	var pts := [Vector2(26, 86), Vector2(52, 86), Vector2(60, 66), Vector2(70, 104), Vector2(80, 74), Vector2(88, 86), Vector2(134, 86)]
	for i in pts.size() - 1:
		_line(img, pts[i], pts[i + 1], 2.4, Color(0.7, 1.0, 0.95))
	for k in 3:
		_line(img, Vector2(28, 56 + k * 4), Vector2(28 + 22 + k * 8, 56 + k * 4), 1.6, Color(0.5, 0.85, 0.85))
	# yellow button and a small square button
	_circle(img, 188, 66, 17, edge)
	_circle(img, 188, 66, 14, Color(1.0, 0.8, 0.1))
	_circle(img, 183, 61, 4, Color(1.0, 0.95, 0.6))
	_rrect(img, 168, 96, 206, 124, 5, edge)
	_rrect(img, 171, 99, 203, 121, 4, Color(0.95, 0.95, 0.95))
	# key pad
	for r in 3:
		for c in 3:
			var x := 22 + c * 30
			var y := 134 + r * 26
			_rrect(img, x, y, x + 24, y + 20, 4, Color(0.3, 0.33, 0.38))
			_rrect(img, x + 2, y + 2, x + 22, y + 10, 3, Color(0.42, 0.46, 0.52))
	# round buttons
	_circle(img, 168, 176, 22, Color(0.12, 0.2, 0.42))
	_circle(img, 168, 176, 15, accent.lightened(0.15))
	_circle(img, 163, 171, 4, Color(1, 1, 1, 0.7))
	_circle(img, 222, 188, 14, Color(0.85, 0.22, 0.2))
	_circle(img, 222, 188, 8, Color(0.96, 0.96, 0.96))
	return _finish(key, img, w, h)


# ---------------------------------------------------------------- the face
## Printed face: eyes (white, coloured iris, pupil, highlight), brows, nose and a small mouth.
## `brow_slope` 0 = calm, 1 = very stern (brows slant down toward the nose).
static func face(eye: Color, brow: Color, brow_slope: float, mouth_down := 0.0) -> ImageTexture:
	var key := "face%s%s%s%s" % [eye, brow, brow_slope, mouth_down]
	if _cache.has(key):
		return _cache[key]
	var w := 160
	var h := 136
	var img := _canvas(w, h)
	var ink := Color(0.12, 0.09, 0.1)
	var cx := w * 0.5
	var ey := 62.0
	for side in [-1.0, 1.0]:
		var ex: float = cx + side * 31.0
		_ellipse(img, ex, ey, 17.0, 11.5, ink)                                 # outline
		_ellipse(img, ex, ey, 15.0, 9.5, Color(0.98, 0.98, 0.98))              # white
		_circle(img, ex, ey + 0.5, 8.5, eye)                                  # iris
		_circle(img, ex, ey + 0.5, 4.2, ink)                                   # pupil
		_circle(img, ex - 3.0, ey - 3.0, 2.2, Color(1, 1, 1))                  # highlight
		_line(img, Vector2(ex - 18, ey - 7 + brow_slope * 2.0), Vector2(ex + 18, ey - 9 - brow_slope * 1.0), 3.2, ink)   # upper lid
		# brow: the inner end sits lower when stern
		var inner := Vector2(cx + side * 13.0, ey - 21.0 + brow_slope * 9.0)
		var outer := Vector2(cx + side * 49.0, ey - 28.0 - brow_slope * 2.0)
		_line(img, inner, outer, 6.0, brow)
	_line(img, Vector2(cx - 1.5, 84), Vector2(cx - 4.0, 92), 1.8, Color(0.75, 0.5, 0.45, 0.8))      # nose
	var m0 := Vector2(cx - 17, 108)
	var m1 := Vector2(cx, 108 + mouth_down * 3.0)
	var m2 := Vector2(cx + 17, 108)
	_line(img, m0, m1, 3.6, Color(0.62, 0.24, 0.26))
	_line(img, m1, m2, 3.6, Color(0.62, 0.24, 0.26))
	return _finish(key, img, w, h)


# ---------------------------------------------------------------- the shoulder patch
## Mission patch: dark blue disc, white crescent moon, a green sprout, red rim.
static func patch() -> ImageTexture:
	if _cache.has("patch"):
		return _cache["patch"]
	var w := 96
	var h := 96
	var img := _canvas(w, h)
	_circle(img, 48, 48, 46, Color(0.8, 0.15, 0.15))
	_circle(img, 48, 48, 41, Color(0.08, 0.14, 0.35))
	_circle(img, 48, 48, 28, Color(0.95, 0.95, 0.9))
	_circle(img, 58, 42, 25, Color(0.08, 0.14, 0.35))                          # cut out: crescent
	_line(img, Vector2(42, 74), Vector2(42, 56), 3.5, Color(0.35, 0.85, 0.3))    # sprout stem
	_ellipse(img, 35, 54, 9, 5, Color(0.35, 0.85, 0.3))
	_ellipse(img, 50, 50, 9, 5, Color(0.45, 0.92, 0.35))
	return _finish("patch", img, w, h)


# ---------------------------------------------------------------- drawing helpers (coordinates are final size)
static func _canvas(w: int, h: int) -> Image:
	var img := Image.create(w * SS, h * SS, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _finish(key: String, img: Image, w: int, h: int) -> ImageTexture:
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


static func _blend(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if c.a >= 0.999:
		img.set_pixel(x, y, c)
		return
	var d := img.get_pixel(x, y)
	var a := c.a + d.a * (1.0 - c.a)
	if a <= 0.0:
		return
	var rgb := (Vector3(c.r, c.g, c.b) * c.a + Vector3(d.r, d.g, d.b) * d.a * (1.0 - c.a)) / a
	img.set_pixel(x, y, Color(rgb.x, rgb.y, rgb.z, a))


static func _rrect(img: Image, x0: float, y0: float, x1: float, y1: float, r: float, c: Color) -> void:
	var a := Vector2(x0, y0) * SS
	var b := Vector2(x1, y1) * SS
	var rr := r * SS
	for y in range(int(a.y), int(b.y)):
		for x in range(int(a.x), int(b.x)):
			var px := clampf(float(x) + 0.5, a.x + rr, b.x - rr)
			var py := clampf(float(y) + 0.5, a.y + rr, b.y - rr)
			if Vector2(float(x) + 0.5 - px, float(y) + 0.5 - py).length() <= rr:
				_blend(img, x, y, c)


static func _rrect_outline(img: Image, x0: float, y0: float, x1: float, y1: float, r: float, t: float, c: Color) -> void:
	_rrect(img, x0 - t, y0 - t, x1 + t, y1 + t, r + t, Color(c.r, c.g, c.b, 0.0))     # (no-op, keeps the API symmetrical)
	var a := Vector2(x0, y0) * SS
	var b := Vector2(x1, y1) * SS
	var rr := r * SS
	var tt := t * SS
	for y in range(int(a.y - tt), int(b.y + tt)):
		for x in range(int(a.x - tt), int(b.x + tt)):
			var px := clampf(float(x) + 0.5, a.x + rr, b.x - rr)
			var py := clampf(float(y) + 0.5, a.y + rr, b.y - rr)
			var d := Vector2(float(x) + 0.5 - px, float(y) + 0.5 - py).length()
			if absf(d - rr) <= tt * 0.5:
				_blend(img, x, y, c)


static func _circle(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	_ellipse(img, cx, cy, r, r, c)


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var x0 := int((cx - rx) * SS) - 1
	var x1 := int((cx + rx) * SS) + 1
	var y0 := int((cy - ry) * SS) - 1
	var y1 := int((cy + ry) * SS) + 1
	for y in range(y0, y1):
		for x in range(x0, x1):
			var dx := (float(x) + 0.5) / SS - cx
			var dy := (float(y) + 0.5) / SS - cy
			if (dx * dx) / (rx * rx) + (dy * dy) / (ry * ry) <= 1.0:
				_blend(img, x, y, c)


static func _line(img: Image, p: Vector2, q: Vector2, width: float, c: Color) -> void:
	var lo := Vector2(minf(p.x, q.x), minf(p.y, q.y)) - Vector2.ONE * width
	var hi := Vector2(maxf(p.x, q.x), maxf(p.y, q.y)) + Vector2.ONE * width
	var seg := q - p
	var len2 := maxf(seg.length_squared(), 0.0001)
	for y in range(int(lo.y * SS), int(hi.y * SS)):
		for x in range(int(lo.x * SS), int(hi.x * SS)):
			var pt := Vector2((float(x) + 0.5) / SS, (float(y) + 0.5) / SS)
			var t := clampf((pt - p).dot(seg) / len2, 0.0, 1.0)
			if pt.distance_to(p + seg * t) <= width * 0.5:
				_blend(img, x, y, c)
