class_name SuitTextures
extends RefCounted
## Procedural surface textures for the characters and their gear: suit fabric, leather and brushed metal.
## Nothing to import: the images are generated once (a fraction of a second) and cached.
## Each texture is greyscale-ish and multiplies the material's own colour, so colours stay as designed.
## The materials use triplanar mapping, so the pattern has the same size on every part of the model.
## Switch the whole thing off with ENABLED.

const ENABLED := true
const SIZE := 128

static var _cache: Dictionary = {}


## Add `kind` ("fabric", "leather" or "metal") to a material. `tiles_per_metre` sets the pattern size.
static func apply(m: StandardMaterial3D, kind: String, tiles_per_metre := 4.0) -> StandardMaterial3D:
	if not ENABLED:
		return m
	var pair := _texture_pair(kind)
	m.albedo_texture = pair[0]
	m.normal_enabled = true
	m.normal_texture = pair[1]
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * tiles_per_metre
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


static func _texture_pair(kind: String) -> Array:
	if _cache.has(kind):
		return _cache[kind]
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.seed = 7
	match kind:
		"fabric":
			n.frequency = 0.25
			for y in SIZE:
				for x in SIZE:
					# woven threads: a 2x2 basket weave with a little noise, plus a faint quilt line
					var weave := 1.0 if (((x / 2) + (y / 2)) % 2 == 0) else 0.0
					var thread := 0.5 + 0.5 * sin(float(x) * PI) * sin(float(y) * PI)
					var h := 0.55 * weave + 0.25 * thread + 0.2 * (n.get_noise_2d(x, y) * 0.5 + 0.5)
					height.set_pixel(x, y, Color(h, h, h))
					var v := 0.86 + 0.14 * h
					if x % 64 < 2 or y % 64 < 2:
						v *= 0.82                              # seam
					albedo.set_pixel(x, y, Color(v, v, v))
		"leather":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			n.frequency = 0.09
			var fine := FastNoiseLite.new()
			fine.seed = 3
			fine.frequency = 0.5
			for y in SIZE:
				for x in SIZE:
					var c := clampf(n.get_noise_2d(x, y) * 0.5 + 0.5, 0.0, 1.0)      # pebbled grain
					var h := 0.7 * c + 0.3 * (fine.get_noise_2d(x, y) * 0.5 + 0.5)
					height.set_pixel(x, y, Color(h, h, h))
					var v := 0.55 + 0.45 * h
					albedo.set_pixel(x, y, Color(v, v * 0.97, v * 0.93))
		_:
			# brushed metal: long horizontal streaks
			n.frequency = 1.0
			for y in SIZE:
				for x in SIZE:
					var s := n.get_noise_2d(float(x) * 0.02, float(y) * 0.9)
					var s2 := n.get_noise_2d(float(x) * 0.05 + 40.0, float(y) * 2.3)
					var h := 0.5 + 0.35 * s + 0.15 * s2
					height.set_pixel(x, y, Color(h, h, h))
					var v := 0.8 + 0.2 * h
					albedo.set_pixel(x, y, Color(v, v, v * 1.02))
	albedo.generate_mipmaps()
	var normal := height.duplicate() as Image
	normal.convert(Image.FORMAT_RGB8)
	normal.bump_map_to_normal_map(2.0 if kind != "metal" else 1.2)
	normal.generate_mipmaps()
	var pair := [ImageTexture.create_from_image(albedo), ImageTexture.create_from_image(normal)]
	_cache[kind] = pair
	return pair
