shader_type sky;
// The city's sky: a clear blue overhead that pales towards the horizon, the sun's disc and glow, and soft
// fair-weather clouds. The clouds don't move (TIME is not used), so the sky's lighting is rebuilt only when the
// time of day changes its colours, as with the built-in sky. That is done in steps, for it costs a lot; what one sees
// of the sky follows the hour evenly: its colours are the global sky_now_... (scripts/daynight.gd), which rebuild nothing.

uniform vec3 sky_top_color : source_color = vec3(0.16, 0.4, 0.8);
uniform vec3 sky_horizon_color : source_color = vec3(0.62, 0.77, 0.92);
uniform vec3 ground_horizon_color : source_color = vec3(0.6, 0.62, 0.64);
uniform vec3 ground_bottom_color : source_color = vec3(0.2, 0.2, 0.22);
uniform float sky_curve = 0.14;
uniform float sun_angle_max = 20.0;
uniform float sun_curve = 0.15;
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.72, 0.78, 0.88);
uniform float cloud_cover = 0.55;
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform float night = 0.0;
uniform float storm = 0.0;   // v75: 0..1 heavy rain clouds: a low, dark, ragged deck instead of fair-weather clouds

global uniform vec3 sky_now_top;
global uniform vec3 sky_now_hor;
global uniform vec3 sky_now_gh;
global uniform vec3 sky_now_gb;
global uniform vec3 sky_now_cloud;
global uniform vec3 sky_now_shade;
global uniform vec3 sky_now_sun;        // towards the sun
global uniform vec3 sky_now_sunlight;
global uniform vec4 sky_now_k;          // night, cloud cover, storm, a low sun

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	bool seen = !AT_CUBEMAP_PASS;
	vec3 top_ = seen ? sky_now_top : sky_top_color;
	vec3 hor_ = seen ? sky_now_hor : sky_horizon_color;
	vec3 gh_ = seen ? sky_now_gh : ground_horizon_color;
	vec3 gb_ = seen ? sky_now_gb : ground_bottom_color;
	vec3 cl_ = seen ? sky_now_cloud : cloud_color;
	vec3 cs_ = seen ? sky_now_shade : cloud_shade;
	float night_ = seen ? sky_now_k.x : night;
	float cover_ = seen ? sky_now_k.y : cloud_cover;
	float storm_ = seen ? sky_now_k.z : storm;
	vec3 col;
	if (d.y >= 0.0) {
		// the air over the plain is thick and bright: the blue begins some way above the roofs
		float c = clamp(1.0 - pow(1.0 - d.y, 1.0 / max(sky_curve, 0.01)), 0.0, 1.0);
		col = mix(hor_, top_, c);
		// a low sun: between the gold below and the blue above the sky is pale and a little green, never mauve
		col += seen ? vec3(-0.035, 0.055, 0.050) * (sky_now_k.w * 4.0 * c * (1.0 - c)) : vec3(0.0);
	} else {
		float c = clamp(-d.y * 3.0 - 0.06, 0.0, 1.0);
		col = mix(hor_ * 0.94, gb_, c);
	}
	// the sun
	if (LIGHT0_ENABLED) {
		float a = acos(clamp(dot(d, seen ? sky_now_sun : LIGHT0_DIRECTION), -1.0, 1.0));
		float disc = 1.0 - smoothstep(LIGHT0_SIZE * 0.5, LIGHT0_SIZE * 0.5 + 0.004, a);
		float glow = pow(clamp(1.0 - a / radians(seen ? mix(20.0, 3.0, night_) : sun_angle_max), 0.0, 1.0), 1.0 / max(seen ? mix(0.15, 0.05, night_) : sun_curve, 0.01) * 0.25);
		col += (seen ? sky_now_sunlight : LIGHT0_COLOR * LIGHT0_ENERGY) * (disc * 12.0 + glow * 0.25) * step(0.0, d.y + 0.02);
	}
	// clouds: worked out beforehand under this very sun (tools/sky/bake_clouds.py); the hour gives them their colours
	if (d.y > 0.004 && !AT_CUBEMAP_PASS) {
		float el = asin(clamp(d.y, 0.0, 1.0));
		vec2 at_ = vec2(atan(d.x, -d.z) / TAU + 0.5, 1.0 - sqrt(el / (PI * 0.5)));
		vec3 c3 = textureLod(clouds, at_, 0.0).rgb;
		// their ragged edges are finer than the picture
		vec2 q = d.xz / (d.y + 0.12);
		float rag = noise(q * 31.0) * 0.6 + noise(q * 67.0 + 5.3) * 0.4 - 0.5;
		float cov = clamp(c3.b + rag * 0.30 * c3.b * (1.0 - c3.b) * 2.0, 0.0, 1.0);
		vec3 cc = cs_ * c3.g + cl_ * c3.r * 1.5 * (1.0 + rag * 0.05);
		cc = mix(cc, col * 1.35, night_ * 0.92);
		if (storm_ > 0.0) {
			// rain clouds: one heavy deck with darker bellies and lighter, torn edges, seen low over the roofs
			vec2 su = d.xz / (d.y + 0.03) * 0.55;
			float b = fbm(su * 2.1 + vec2(1.3, 5.1));
			float det = fbm(su * 6.5 + vec2(4.2, 0.7) + b * 1.5);
			vec3 belly = vec3(0.13, 0.14, 0.165);
			vec3 edge = vec3(0.44, 0.46, 0.5);
			vec3 sc = mix(belly, edge, smoothstep(0.32, 0.78, b * 0.65 + det * 0.45));
			// low torn scud passing under the deck
			float scud = smoothstep(0.55, 0.75, fbm(su * 4.0 + vec2(9.1, 3.3)));
			sc = mix(sc, belly * 0.8, scud * 0.6);
			sc = mix(sc, sc * 0.18 + col * 0.25, night_ * 0.85);
			cc = mix(cc, sc, storm_);
			cov = mix(cov, 1.0, storm_ * 0.92);
		}
		// a grey day: the open blue closes too
		float shut = clamp((cover_ - 0.55) / 0.42, 0.0, 1.0);
		cov = mix(cov, 1.0, shut * 0.55);
		col = mix(col, cc, cov * mix(1.0, smoothstep(0.02, 0.25, d.y), storm_));
		// the horizon under a storm_: grey murk where the rain hides the distance
		col = mix(col, mix(vec3(0.3, 0.32, 0.35), col, smoothstep(0.0, 0.3, d.y)) * mix(1.0, 0.25, night_), storm_ * 0.7 * (1.0 - smoothstep(0.0, 0.3, d.y)));
	} else if (d.y > 0.02) {
		// the lighting pass gets the clouds' average, so the ambient doesn't flicker
		col = mix(col, mix(cs_, col * 0.6, night_), cover_ * 0.35 * smoothstep(0.02, 0.25, d.y));
		col = mix(col, mix(vec3(0.22, 0.23, 0.26), col * 0.4, night_), storm_ * 0.6 * smoothstep(0.02, 0.25, d.y));
	}
	// far mountains on the horizon: the Zarafshan range in the south with snow on its peaks, low blue ridges elsewhere
	if (d.y < 0.16 && d.y > -0.05) {
		float az = atan(d.x, -d.z);
		float north = 1.0 - smoothstep(0.2, 1.5, abs(mod(az - 2.75 + PI, TAU) - PI));
		float r1 = (0.014 + 0.062 * north) * (0.45 + 0.75 * fbm(vec2(az * 3.1 + 11.0, 0.5)));
		r1 += 0.012 * noise(vec2(az * 40.0, 2.0)) * (0.3 + north);
		float r2 = (0.008 + 0.016 * north) * (0.5 + 0.7 * fbm(vec2(az * 5.3 + 3.0, 4.2)));
		vec3 haze = mix(hor_, gh_, 0.25);
		if (d.y < r1) {
			vec3 far_col = mix(vec3(0.33, 0.41, 0.55), haze, 0.87 - 0.57 * north + 0.28 * north * smoothstep(0.0, 0.06, r1 - d.y) + 0.23 * storm_);
			// snow on the high peaks, lit on the sun's side
			float snowline = r1 - (0.012 + 0.007 * noise(vec2(az * 60.0, 1.0))) * north;
			float sn = smoothstep(snowline - 0.002, snowline + 0.002, d.y) * smoothstep(0.034, 0.055, r1) * smoothstep(0.5, 0.9, north);
			far_col = mix(far_col, mix(vec3(0.93, 0.95, 1.0), haze, 0.65 * storm_), sn * 0.9 * (1.0 - 0.75 * night_));
			// Break the snow line into ridges and shaded gullies.
			float gully=noise(vec2(az*98.0+d.y*34.0,d.y*28.0));
			far_col*=1.0+(gully-0.5)*0.31*north*(1.0-storm_);
			far_col = mix(far_col, vec3(0.30, 0.32, 0.35), storm_ * 0.85);      // (behind the rain hardly to be seen)
			col = mix(far_col, col * 0.45, night_ * 0.96);
		}
		if (d.y < r2) {
			// the far plain melts into the air: no edge between it and the last houses
			vec3 near_col = mix(mix(vec3(0.33, 0.37, 0.40), haze, mix(0.90, 0.72, north)), hor_ * 0.90, 1.0 - smoothstep(-0.004, r2, d.y));
			col = mix(near_col, col * 0.25, night_ * 0.85);
		}
	}
	COLOR = col;
}
