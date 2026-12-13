shader_type sky;
// The sky of the atmosphere planets, seen from wherever the camera is on a tiny round world.
//  - a gradient from the horizon colour up to the zenith, measured against the LOCAL up (`up`, updated by
//    stage.gd every frame), so it looks right on every side of the planet
//  - a glow around the sun, optional drifting dust bands (Mars), optional sparkles (the pink planet),
//    optional stars and a slow aurora (the ice planet)
// Everything is a function of the view direction and TIME, no textures.

uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_dir = vec3(0.4, 0.4, 0.8);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.75, 0.4);
uniform vec3 zenith_color : source_color = vec3(0.8, 0.4, 0.2);
uniform vec3 haze_color : source_color = vec3(1.0, 0.65, 0.3);
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.6);
uniform float dust = 0.0;
uniform float sparkle = 0.0;
uniform float stars = 0.0;
uniform float aurora = 0.0;
uniform vec3 aurora_a : source_color = vec3(0.15, 1.0, 0.55);
uniform vec3 aurora_b : source_color = vec3(0.55, 0.25, 1.0);

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Little twinkling points scattered over the whole sky: `scale` = how many cells across.
float twinkles(vec3 dir, float scale, float density, float speed, float time) {
	vec3 p = dir * scale;
	vec3 id = floor(p);
	float h = hash31(id);
	if (h > density) {
		return 0.0;
	}
	vec3 jitter = vec3(hash31(id + 1.7), hash31(id + 5.3), hash31(id + 9.1));
	float d = length(p - (id + 0.2 + 0.6 * jitter));
	float core = smoothstep(0.28, 0.0, d);
	float tw = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(time * speed * (0.6 + h * 8.0) + h * 80.0), 2.0);
	return core * tw;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 u = normalize(up);
	float h = dot(dir, u);                          // -1 straight down .. 1 straight up
	float t = smoothstep(-0.20, 0.85, h);
	vec3 col = mix(horizon_color, zenith_color, pow(t, 0.75));
	// below the horizon: the same colour as the horizon, a little darker (the planet hides most of it)
	col = mix(col, horizon_color * 0.8, smoothstep(0.0, -0.4, h));

	// sun glow
	float s = max(dot(dir, normalize(sun_dir)), 0.0);
	col += sun_color * (0.45 * pow(s, 10.0) + 0.9 * pow(s, 90.0));
	col = mix(col, sun_color, smoothstep(0.9992, 0.9996, s));   // the disc itself

	// haze lying on the horizon
	float band = exp(-abs(h) * 5.0);
	col = mix(col, haze_color, band * 0.55);

	// east / north for anything that wants an azimuth
	vec3 east = normalize(cross(u, abs(u.y) > 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0)));
	vec3 north = cross(east, u);
	float az = atan(dot(dir, north), dot(dir, east));

	if (dust > 0.0) {
		// slow streaks of dust in the air
		float streak = vnoise(vec2(az * 5.0 + TIME * 0.015, h * 9.0)) * 0.6 + vnoise(vec2(az * 13.0 - TIME * 0.02, h * 22.0)) * 0.4;
		float lane = smoothstep(0.05, 0.7, h) * (1.0 - smoothstep(0.7, 1.0, h));
		col = mix(col, haze_color * 1.05, dust * 0.30 * streak * (0.25 + lane));
	}
	if (sparkle > 0.0) {
		float k = twinkles(dir, 34.0, 0.16, 1.0, TIME) + 0.8 * twinkles(dir + 3.1, 70.0, 0.10, 1.7, TIME);
		vec3 tint = mix(vec3(1.0, 0.95, 1.0), vec3(1.0, 0.75, 0.95), hash21(floor(dir.xy * 40.0)));
		col += sparkle * k * tint * 1.3 * smoothstep(-0.15, 0.2, h);
	}
	if (stars > 0.0) {
		float k = twinkles(dir, 40.0, 0.09, 0.6, TIME) + 0.6 * twinkles(dir + 7.7, 90.0, 0.07, 0.9, TIME);
		col += stars * k * vec3(0.85, 0.92, 1.0) * smoothstep(-0.05, 0.25, h);
	}
	if (aurora > 0.0) {
		// Curtains: a wandering ribbon in azimuth, with fine vertical rays, hanging between two heights.
		float drift = TIME * 0.05;
		float ribbon = vnoise(vec2(az * 2.2 + drift, 3.0)) * 0.7 + vnoise(vec2(az * 5.0 - drift * 1.7, 8.0)) * 0.3;
		float rays = 0.55 + 0.45 * vnoise(vec2(az * 55.0 + sin(TIME * 0.2) * 2.0, h * 3.0));
		float height = smoothstep(0.08, 0.28, h) * (1.0 - smoothstep(0.45, 0.95, h));
		float wave = 0.65 + 0.35 * sin(h * 9.0 + az * 3.0 + TIME * 0.5);
		float amount = smoothstep(0.30, 0.85, ribbon) * rays * height * wave;
		vec3 ac = mix(aurora_a, aurora_b, smoothstep(0.25, 0.8, h));
		col += aurora * amount * ac * 1.6;
	}
	COLOR = col;
}
