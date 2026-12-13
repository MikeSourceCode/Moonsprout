shader_type spatial;
// Procedural lunar regolith for a ROUND moon, evaluated per pixel (no textures, no startup cost).
//  - craters at five scales (bowl + crisp rim), pebbles and fine grain
//  - triplanar: the 2D pattern is projected along X, Y and Z and blended by the surface normal,
//    so there is no stretching or seam on a sphere
//  - the normal is bent around the real geometric normal (not "up"), so the sun lights the
//    planet correctly (terminator, dark side)
//  - detail smaller than a pixel fades out by itself (fp = pixel size in metres): no shimmer, and
//    far away pixels only run the cheap big-crater layers

uniform vec3 light_soil : source_color = vec3(0.60, 0.59, 0.56);
uniform vec3 dark_soil : source_color = vec3(0.34, 0.33, 0.32);
uniform float crater_strength : hint_range(0.0, 3.0) = 1.0;
uniform float grain_strength : hint_range(0.0, 3.0) = 1.0;
uniform float pebble_strength : hint_range(0.0, 4.0) = 1.0;
// Other planets (see stage_def.gd). All zero = the plain moon.
uniform float rugged : hint_range(0.0, 3.0) = 0.0;      // ridges and dunes, big and small
uniform float ripple : hint_range(0.0, 3.0) = 0.0;      // wind ripples in the sand
uniform float sparkle : hint_range(0.0, 2.0) = 0.0;     // glints in the ground
uniform vec3 sparkle_color : source_color = vec3(1.0, 0.8, 1.0);
uniform float ice : hint_range(0.0, 1.0) = 0.0;         // glossy, cracked

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// ---- BEGIN SHARED (this block is also compiled by the WebGL test harness) ----
float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Value noise with its analytic derivative: returns (value, d/dx, d/dy).
vec3 vnoise_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	float k1 = b - a;
	float k2 = c - a;
	float k4 = a - b - c + d;
	return vec3(a + k1 * u.x + k2 * u.y + k4 * u.x * u.y,
			du.x * (k1 + k4 * u.y),
			du.y * (k2 + k4 * u.x));
}

// Slope of the fine soil grain (4 octaves, one noise lookup each thanks to the analytic derivative).
vec2 grain_grad(vec2 p, float fp) {
	vec2 g = vec2(0.0);
	float wl = 0.30;
	float amp = 0.030;
	mat2 rot = mat2(vec2(1.0, 0.0), vec2(0.0, 1.0));
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));    // every octave is rotated: no visible grid
	for (int k = 0; k < 4; k++) {
		float fade = smoothstep(2.0 * fp, 6.0 * fp, wl);
		if (fade <= 0.0) {
			break;
		}
		vec3 n = vnoise_d(rot * p / wl + float(k) * 17.3);
		g += amp * fade * (n.yz * rot) / wl;                 // (n.yz * rot) = transpose(rot) * n.yz
		rot = turn * rot;
		wl *= 0.42;
		amp *= 0.50;
	}
	return g;
}

// One layer of craters on a jittered grid. cell = grid size (m), rmin/rmax = radius as a fraction
// of the cell, chance = probability that a cell holds a crater, depth_ratio = depth / radius.
void crater_layer(vec2 p, float fp, float cell, float rmin, float rmax, float chance, float seed, float depth_ratio, inout vec2 grad, inout float shade) {
	float feature = 0.5 * rmin * cell;
	float fade = smoothstep(1.5 * fp, 5.0 * fp, feature);
	if (fade <= 0.0) {
		return;
	}
	vec2 id = floor(p / cell);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = id + vec2(float(i), float(j));
			if (hash21(c + seed * 37.1) > chance) {
				continue;
			}
			vec2 jitter = hash22(c * 1.7 + seed * 53.3);
			vec2 centre = (c + 0.15 + 0.7 * jitter) * cell;
			float r = mix(rmin, rmax, hash21(c + seed * 71.7 + 9.0)) * cell;
			vec2 dv = p - centre;
			float d = length(dv);
			if (d > 1.7 * r || d < 0.0001) {
				continue;
			}
			float rnd = hash21(c + seed * 11.3 + 3.0);
			float wob = 1.0 + 0.16 * (vnoise(dv / r * 1.8 + centre) - 0.5);   // irregular outline
			float q = d / (r * wob);
			float depth = depth_ratio * r * (0.7 + 0.6 * rnd);
			float dh = 0.0;
			float inside = 0.0;
			if (q < 1.0) {
				dh = 2.0 * depth * q;          // bowl: h = -depth * (1 - q^2)
				inside = 1.0 - q * q;
			}
			float e = (q - 1.0) / 0.08;        // narrow raised rim = crisp crest line
			float ridge = exp(-e * e);
			dh += (0.15 + 0.25 * rnd) * depth * ridge * (-2.0 * e / 0.08);
			grad += fade * (dh / r) * (dv / d);
			shade += fade * (0.08 * ridge - 0.16 * inside);
		}
	}
}

// Loose pebbles: small hard-edged domes. Only visible close up (they fade with distance).
void pebble_layer(vec2 p, float fp, float cell, float seed, inout vec2 grad, inout float shade) {
	float fade = smoothstep(1.5 * fp, 5.0 * fp, 0.02);
	if (fade <= 0.0) {
		return;
	}
	vec2 id = floor(p / cell);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = id + vec2(float(i), float(j));
			if (hash21(c + seed * 37.1) > 0.45) {
				continue;
			}
			vec2 centre = (c + 0.2 + 0.6 * hash22(c * 1.3 + seed * 29.9)) * cell;
			float r = mix(0.10, 0.24, hash21(c + seed * 7.7)) * cell;
			vec2 dv = p - centre;
			float d = length(dv);
			if (d >= r || d < 0.0001) {
				continue;
			}
			float q = d / r;
			float s = sqrt(max(1.0 - q * q, 0.04));
			float hgt = 0.55 * r;                       // h = hgt * s, a squashed dome
			grad += fade * (-hgt * q / s / r) * (dv / d);
			shade -= fade * 0.10 * (1.0 - q * q);
		}
	}
}

// Evaluate the moon surface in local tangent space of the given 2D coordinate plane (XY, XZ, or YZ).
// Returns (normal in plane coords, albedo).
void moon_surface_2d(vec2 p, float fp, float crater_k, float pebble_k, float grain_k, vec3 soil_a, vec3 soil_b, out vec2 n_plane, out vec3 albedo) {
	vec2 grad = vec2(0.0);
	float shade = 0.0;
	crater_layer(p, fp, 20.0, 0.22, 0.40, 0.60, 1.0, 0.18, grad, shade);
	crater_layer(p, fp, 8.0, 0.15, 0.38, 0.70, 2.0, 0.20, grad, shade);
	crater_layer(p, fp, 3.0, 0.13, 0.35, 0.55, 3.0, 0.20, grad, shade);
	crater_layer(p, fp, 0.9, 0.15, 0.40, 0.60, 4.0, 0.18, grad, shade);
	crater_layer(p, fp, 0.3, 0.15, 0.40, 0.50, 5.0, 0.18, grad, shade);
	grad *= crater_k;
	vec2 grad_p = vec2(0.0);
	float shade_p = 0.0;
	pebble_layer(p, fp, 0.4, 6.0, grad_p, shade_p);
	grad += pebble_k * grad_p;
	shade += shade_p * pebble_k / max(crater_k, 0.001);
	grad += grain_k * grain_grad(p, fp);
	n_plane = normalize(vec2(-grad.x, -grad.y));  // in the 2D plane coords

	float patches = vnoise(p * 0.11) * 0.6 + vnoise(p * 0.37 + 5.0) * 0.4;
	albedo = mix(soil_b, soil_a, smoothstep(0.25, 0.75, patches));
	albedo *= 1.0 + clamp(shade * crater_k, -0.35, 0.30);
	float speck = vnoise(p * 23.0) - 0.5;
	albedo *= 1.0 + 0.30 * speck * smoothstep(2.0 * fp, 6.0 * fp, 0.043);
}

// Triplanar projection: evaluate the 2D pattern on the three axis planes (XY, XZ, YZ),
// then blend the three normals and albedos by the absolute geometric normal components.
void moon_surface_triplanar(vec3 p, float fp, float crater_k, float pebble_k, float grain_k, vec3 soil_a, vec3 soil_b, out vec3 n_world, out vec3 albedo) {
	// XY plane (Z normal)
	vec2 n_xy; vec3 a_xy;
	moon_surface_2d(p.xy, fp, crater_k, pebble_k, grain_k, soil_a, soil_b, n_xy, a_xy);
	vec3 n1 = vec3(n_xy.x, n_xy.y, 1.0);
	
	// XZ plane (Y normal) - the original ground plane
	vec2 n_xz; vec3 a_xz;
	moon_surface_2d(p.xz, fp, crater_k, pebble_k, grain_k, soil_a, soil_b, n_xz, a_xz);
	vec3 n2 = vec3(n_xz.x, 1.0, n_xz.y);
	
	// YZ plane (X normal)
	vec2 n_yz; vec3 a_yz;
	moon_surface_2d(p.yz, fp, crater_k, pebble_k, grain_k, soil_a, soil_b, n_yz, a_yz);
	vec3 n3 = vec3(1.0, n_yz.x, n_yz.y);
	
	// Blend by absolute normal components (classic triplanar)
	vec3 abs_n = abs(world_nrm);
	float sum = abs_n.x + abs_n.y + abs_n.z;
	vec3 w = abs_n / sum;
	
	n_world = normalize(w.x * n1 + w.y * n2 + w.z * n3);
	albedo = w.x * a_xy + w.y * a_xz + w.z * a_yz;
}
// ---- END SHARED ----

// ---- other planets: ridged relief, sand ripples, glints, ice ----
// Gradient of a ridged fractal (sharp crests, soft valleys) in a 2D plane. wl = base wavelength (m).
vec2 ridged_grad(vec2 p, float fp) {
	vec2 g = vec2(0.0);
	float wl = 9.0;
	float amp = 1.6;
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	mat2 rot = mat2(vec2(1.0, 0.0), vec2(0.0, 1.0));
	for (int k = 0; k < 4; k++) {
		float fade = smoothstep(1.5 * fp, 5.0 * fp, wl * 0.5);
		if (fade <= 0.0) {
			break;
		}
		vec3 n = vnoise_d(rot * p / wl + float(k) * 11.7);
		float s = sign(n.x - 0.5);
		g += fade * amp * (-s * 2.0) * (n.yz * rot) / wl;
		rot = turn * rot;
		wl *= 0.38;
		amp *= 0.55;
	}
	return g;
}

// World-space push on the normal from ridged relief, blended over the three planes like the soil.
vec3 rugged_push(vec3 p, float fp) {
	vec3 w = abs(world_nrm);
	w /= (w.x + w.y + w.z);
	vec2 a = ridged_grad(p.xy, fp);
	vec2 b = ridged_grad(p.xz, fp);
	vec2 c = ridged_grad(p.yz, fp);
	return w.z * vec3(-a.x, -a.y, 0.0) + w.y * vec3(-b.x, 0.0, -b.y) + w.x * vec3(0.0, -c.x, -c.y);
}

// Long wind ripples, bent by a slow noise so they never look ruled.
vec3 ripple_push(vec3 p, float fp) {
	vec3 dir = normalize(vec3(0.62, 0.25, 0.74));
	float warp = vnoise(p.xz * 0.12 + p.y * 0.09) * 5.0 + vnoise(p.xy * 0.4) * 0.9;
	float k = 2.6;
	float fade = smoothstep(1.0 * fp, 4.0 * fp, 0.6);
	float ph = k * (dot(p, dir) + warp);
	vec3 g = dir * cos(ph) * 0.12 * k * 0.5 * fade;
	return -(g - world_nrm * dot(g, world_nrm));
}

void fragment() {
	vec3 p = world_pos;
	float fp = max(length(fwidth(p)), 0.0005);
	vec3 n;
	vec3 col;
	moon_surface_triplanar(p, fp, crater_strength, pebble_strength, grain_strength, light_soil, dark_soil, n, col);
	if (rugged > 0.0) {
		n += rugged * 0.32 * rugged_push(p, fp);
	}
	if (ripple > 0.0) {
		n += ripple * ripple_push(p, fp);
	}
	n = normalize(n);
	float gloss = 0.0;
	if (ice > 0.0) {
		float c = (vnoise(p.xy * 0.55) + vnoise(p.yz * 0.55) + vnoise(p.xz * 0.55)) / 3.0;
		float vein = 1.0 - smoothstep(0.0, 0.035, abs(c - 0.5));
		float c2 = (vnoise(p.xy * 1.9 + 4.0) + vnoise(p.yz * 1.9 + 4.0) + vnoise(p.xz * 1.9 + 4.0)) / 3.0;
		float vein2 = 1.0 - smoothstep(0.0, 0.03, abs(c2 - 0.5));
		col = mix(col, vec3(0.88, 0.96, 1.0), 0.45 * vein * ice);          // frost lines
		col = mix(col, vec3(0.10, 0.22, 0.45), 0.35 * vein2 * ice);         // deep cracks
		gloss = ice;
	}
	ALBEDO = col;
	ROUGHNESS = mix(1.0, 0.28, gloss);
	SPECULAR = mix(0.12, 0.75, gloss);
	if (sparkle > 0.0) {
		vec3 q = floor(p * 28.0);
		float hsh = hash21(q.xy + q.z * 17.3);
		float on = step(0.93, hsh) * (1.0 - smoothstep(0.012, 0.06, fp));
		float tw = pow(0.5 + 0.5 * sin(TIME * (1.5 + 2.0 * hsh) + hsh * 60.0), 3.0);
		EMISSION = sparkle_color * sparkle * on * tw * 1.8;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
