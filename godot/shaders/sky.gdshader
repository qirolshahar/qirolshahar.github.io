shader_type sky;
// The city's sky: a clear blue overhead that pales towards the horizon, the sun's disc and glow, and soft
// fair-weather clouds. The clouds don't move (TIME is not used), so the sky's lighting is rebuilt only when the
// time of day changes its colours, as with the built-in sky.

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
	vec3 col;
	if (d.y >= 0.0) {
		// the air over the plain is thick and bright: the blue begins some way above the roofs
		float c = clamp(1.0 - pow(1.0 - d.y, 1.0 / max(sky_curve, 0.01)), 0.0, 1.0);
		col = mix(sky_horizon_color, sky_top_color, c);
	} else {
		float c = clamp(-d.y * 3.0 - 0.06, 0.0, 1.0);
		col = mix(sky_horizon_color * 0.94, ground_bottom_color, c);
	}
	// the sun
	if (LIGHT0_ENABLED) {
		float a = acos(clamp(dot(d, LIGHT0_DIRECTION), -1.0, 1.0));
		float disc = 1.0 - smoothstep(LIGHT0_SIZE * 0.5, LIGHT0_SIZE * 0.5 + 0.004, a);
		float glow = pow(clamp(1.0 - a / radians(sun_angle_max), 0.0, 1.0), 1.0 / max(sun_curve, 0.01) * 0.25);
		col += LIGHT0_COLOR * LIGHT0_ENERGY * (disc * 12.0 + glow * 0.25) * step(0.0, d.y + 0.02);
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
		vec3 cc = cloud_shade * c3.g + cloud_color * c3.r * 1.5 * (1.0 + rag * 0.05);
		cc = mix(cc, col * 1.35, night * 0.92);
		if (storm > 0.0) {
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
			sc = mix(sc, sc * 0.18 + col * 0.25, night * 0.85);
			cc = mix(cc, sc, storm);
			cov = mix(cov, 1.0, storm * 0.92);
		}
		// a grey day: the open blue closes too
		float shut = clamp((cloud_cover - 0.55) / 0.42, 0.0, 1.0);
		cov = mix(cov, 1.0, shut * 0.55);
		col = mix(col, cc, cov * mix(1.0, smoothstep(0.02, 0.25, d.y), storm));
		// the horizon under a storm: grey murk where the rain hides the distance
		col = mix(col, mix(vec3(0.3, 0.32, 0.35), col, smoothstep(0.0, 0.3, d.y)) * mix(1.0, 0.25, night), storm * 0.7 * (1.0 - smoothstep(0.0, 0.3, d.y)));
	} else if (d.y > 0.02) {
		// the lighting pass gets the clouds' average, so the ambient doesn't flicker
		col = mix(col, mix(cloud_shade, col * 0.6, night), cloud_cover * 0.35 * smoothstep(0.02, 0.25, d.y));
		col = mix(col, mix(vec3(0.22, 0.23, 0.26), col * 0.4, night), storm * 0.6 * smoothstep(0.02, 0.25, d.y));
	}
	// far mountains on the horizon: the Zarafshan range in the south with snow on its peaks, low blue ridges elsewhere
	if (d.y < 0.16 && d.y > -0.05) {
		float az = atan(d.x, -d.z);
		float north = 1.0 - smoothstep(0.2, 1.5, abs(mod(az - 2.75 + PI, TAU) - PI));
		float r1 = (0.014 + 0.062 * north) * (0.45 + 0.75 * fbm(vec2(az * 3.1 + 11.0, 0.5)));
		r1 += 0.012 * noise(vec2(az * 40.0, 2.0)) * (0.3 + north);
		float r2 = (0.008 + 0.016 * north) * (0.5 + 0.7 * fbm(vec2(az * 5.3 + 3.0, 4.2)));
		vec3 haze = mix(sky_horizon_color, ground_horizon_color, 0.25);
		if (d.y < r1) {
			vec3 far_col = mix(vec3(0.33, 0.41, 0.55), haze, 0.87 - 0.57 * north + 0.28 * north * smoothstep(0.0, 0.06, r1 - d.y) + 0.23 * storm);
			// snow on the high peaks, lit on the sun's side
			float snowline = r1 - (0.012 + 0.007 * noise(vec2(az * 60.0, 1.0))) * north;
			float sn = smoothstep(snowline - 0.002, snowline + 0.002, d.y) * smoothstep(0.034, 0.055, r1) * smoothstep(0.5, 0.9, north);
			far_col = mix(far_col, mix(vec3(0.93, 0.95, 1.0), haze, 0.65 * storm), sn * 0.9 * (1.0 - 0.75 * night));
			// Break the snow line into ridges and shaded gullies.
			float gully=noise(vec2(az*98.0+d.y*34.0,d.y*28.0));
			far_col*=1.0+(gully-0.5)*0.31*north*(1.0-storm);
			far_col = mix(far_col, vec3(0.30, 0.32, 0.35), storm * 0.85);      // (behind the rain hardly to be seen)
			col = mix(far_col, col * 0.45, night * 0.96);
		}
		if (d.y < r2) {
			// the far plain melts into the air: no edge between it and the last houses
			vec3 near_col = mix(mix(vec3(0.33, 0.37, 0.40), haze, mix(0.90, 0.72, north)), sky_horizon_color * 0.90, 1.0 - smoothstep(-0.004, r2, d.y));
			col = mix(near_col, col * 0.25, night * 0.85);
		}
	}
	COLOR = col;
}
