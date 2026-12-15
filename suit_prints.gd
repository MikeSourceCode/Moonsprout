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
## Size of the printed face band on the head, in metres, and its texture (1000 pixels per metre).
## The band wraps round the front of the cylinder head: FACE_SPAN_DEG each side of the middle.
const FACE_W := 384
const FACE_H := 160
const FACE_SPAN_DEG := 55.0
const FACE_HALF_H := 0.08
## Your own face pictures (art/faces/<role>_wrap.png) are printed this much bigger than the drawn face.
const WRAP_SCALE := 1.4


## Anime-style printed face for the curved band: big glossy eyes (dark upper lash line with a flick, white,
## shaded coloured iris, pupil and two highlights), a soft eyelid crease, curved brows, rosy cheeks with a few
## hatch strokes, a tiny nose and a small smile. `brow_slope` 0..1 tilts the brows toward stern, `mouth_down`
## 0..1 flattens the smile (kept gentle: it is a game for kids).
static func face(eye: Color, brow: Color, brow_slope: float, mouth_down := 0.0) -> ImageTexture:
	var key := "face2%s%s%s%s" % [eye, brow, brow_slope, mouth_down]
	if _cache.has(key):
		return _cache[key]
	var w := FACE_W
	var h := FACE_H
	var img := _canvas(w, h)
	var lash := Color(0.2, 0.1, 0.1)
	var cx := w * 0.5
	var ey := 80.0
	var tilt := (brow_slope - 0.4) * 9.0                  # + = inner end lower
	var K := 1.3                                          # eye size
	for side in [-1.0, 1.0]:
		var ex: float = cx + side * 66.0
		# blush first, so the eye sits on top of it
		_soft_ellipse(img, cx + side * 98.0, 128.0, 30.0, 13.0, Color(1.0, 0.42, 0.48, 0.5))
		for k in 3:
			var hx: float = cx + side * (88.0 + k * 9.0)
			_line(img, Vector2(hx - 3.0, 133.0), Vector2(hx + 3.0, 122.0), 2.0, Color(1.0, 0.75, 0.78, 0.65))
		# white of the eye, a touch of shade under the lid
		_ellipse(img, ex, ey, 33.0 * K, 34.0 * K, Color(0.97, 0.97, 0.99))
		_ellipse(img, ex, ey - 22.0 * K, 30.0 * K, 11.0 * K, Color(0.82, 0.83, 0.9, 0.55))
		# iris: dark rim, body, light lower glow
		_ellipse(img, ex, ey + 2.0 * K, 25.0 * K, 30.0 * K, eye.darkened(0.6))
		_ellipse(img, ex, ey + 3.0 * K, 22.5 * K, 27.5 * K, eye)
		_ellipse(img, ex, ey + 12.0 * K, 17.0 * K, 14.0 * K, eye.lightened(0.3))
		_ellipse(img, ex, ey + 16.0 * K, 11.0 * K, 7.0 * K, eye.lightened(0.55))
		_ellipse(img, ex, ey + 1.0 * K, 10.5 * K, 16.0 * K, Color(0.07, 0.05, 0.08))     # pupil
		_circle(img, ex - 9.0 * K, ey - 10.0 * K, 8.0 * K, Color(1, 1, 1))               # big highlight
		_circle(img, ex + 11.0 * K, ey + 11.0 * K, 3.6 * K, Color(1, 1, 1, 0.95))        # small highlight
		# upper lash line: a thick arc over the eye, thicker toward the outer corner, with a little flick
		var prev := Vector2.ZERO
		for i in 15:
			var t := PI * (1.12 + 0.76 * float(i) / 14.0)
			var p := Vector2(ex + cos(t) * 35.0 * K, ey + sin(t) * 36.0 * K + 3.0 * K)
			if i > 0:
				var outer := absf(p.x - cx) > absf(ex - cx)
				_line(img, prev, p, 8.5 if outer else 7.0, lash)
			prev = p
		var corner := Vector2(ex + side * 34.0 * K, ey - 6.0 * K)
		_line(img, corner, corner + Vector2(side * 12.0, -7.0), 5.5, lash)               # outer flick
		_line(img, Vector2(ex - side * 31.0 * K, ey - 3.0 * K), Vector2(ex - side * 35.0 * K, ey + 6.0 * K), 3.5, lash)
		# soft lower lid
		for i in 8:
			var t0 := PI * (0.2 + 0.6 * float(i) / 8.0)
			var t1 := PI * (0.2 + 0.6 * float(i + 1) / 8.0)
			_line(img, Vector2(ex + cos(t0) * 31.0 * K, ey + sin(t0) * 32.0 * K), Vector2(ex + cos(t1) * 31.0 * K, ey + sin(t1) * 32.0 * K), 2.2, Color(0.5, 0.3, 0.3, 0.45))
		# brow: a gentle arch, inner end a little lower
		var b0 := Vector2(cx + side * 30.0, 31.0 + tilt)
		var b1 := Vector2(cx + side * 74.0, 22.0)
		var b2 := Vector2(cx + side * 112.0, 31.0 - tilt * 0.3)
		var bp := b0
		for i in 1 + 10:
			var tt := float(i) / 10.0
			var q := b0.lerp(b1, tt).lerp(b1.lerp(b2, tt), tt)
			if i > 0:
				_line(img, bp, q, 5.5 - 2.0 * absf(tt - 0.5), brow)
			bp = q
	# nose: a soft pinkish dot with a bright spot
	_soft_ellipse(img, cx, 126.0, 7.0, 5.0, Color(0.92, 0.55, 0.5, 0.6))
	_circle(img, cx - 2.0, 124.0, 1.8, Color(1.0, 0.95, 0.9, 0.9))
	# mouth: a small smile with a pink lower lip
	var smile := lerpf(7.0, 0.5, clampf(mouth_down, 0.0, 1.0))
	var mp := Vector2(cx - 15.0, 144.0)
	for i in 1 + 8:
		var tt := float(i) / 8.0
		var q := Vector2(cx - 15.0 + 30.0 * tt, 144.0 + sin(tt * PI) * smile)
		if i > 0:
			_line(img, mp, q, 3.2, Color(0.62, 0.26, 0.3))
		mp = q
	_soft_ellipse(img, cx, 150.0 + smile * 0.3, 9.0, 3.5, Color(1.0, 0.55, 0.6, 0.8))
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


## An ellipse that fades out toward its edge (blush, soft shading).
static func _soft_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	var x0 := int(floor((cx - rx) * SS))
	var x1 := int(ceil((cx + rx) * SS))
	var y0 := int(floor((cy - ry) * SS))
	var y1 := int(ceil((cy + ry) * SS))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) / SS - cx) / rx
			var dy := (float(y) / SS - cy) / ry
			var d := dx * dx + dy * dy
			if d < 1.0:
				_blend(img, x, y, Color(c.r, c.g, c.b, c.a * (1.0 - d) * (1.0 - d * 0.3)))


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
