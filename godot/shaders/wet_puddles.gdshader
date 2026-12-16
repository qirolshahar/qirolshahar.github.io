shader_type spatial;
// Rain puddles: drawn as a second pass over the asphalt while the roads are wet. Patches of standing water,
// more and bigger the wetter the road, mirror the sky and the skyline (overcast grey in rain, dark at night);
// while it rains, drops ring their surface. One extra draw, nothing at all once the road has dried.
render_mode blend_mix, depth_draw_never, unshaded, cull_back, shadows_disabled;

uniform float wet = 0.0;        // 0..1 how wet the road is
uniform float rain = 0.0;       // 0..1 how hard it rains now (ripples)
uniform float sky_k = 1.0;      // how bright the mirrored sky is (dims at night)
uniform float overcast = 0.0;   // grey the mirrored sky
uniform vec3 sky_top : source_color = vec3(0.3, 0.48, 0.74);   // the real sky's colours, from the sky material
uniform vec3 sky_hor : source_color = vec3(0.64, 0.7, 0.74);
uniform float far_fade = 180.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float wp_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float wp_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(wp_hash(i), wp_hash(i + vec2(1.0, 0.0)), u.x), mix(wp_hash(i + vec2(0.0, 1.0)), wp_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// rings spreading from rain drops: returns a small slope to tilt the mirror by
vec2 ripples(vec2 p, float t) {
	vec2 g = vec2(0.0);
	for (int l = 0; l < 2; l++) {
		vec2 q = p * (l == 0 ? 1.6 : 2.3) + float(l) * 7.31;
		vec2 c = floor(q);
		vec2 f = fract(q);
		float h = wp_hash(c + float(l) * 19.7);
		vec2 o = vec2(wp_hash(c + 3.1), wp_hash(c + 5.7)) * 0.6 + 0.2;
		float ph = fract(t * (0.8 + 0.5 * h) + h * 9.0);
		vec2 d = f - o;
		float r = length(d);
		float front = ph * 0.45;
		float ring = sin((r - front) * 48.0) * exp(-abs(r - front) * 22.0) * (1.0 - ph);
		g += (r > 0.0001 ? d / r : vec2(0.0)) * ring * step(h, rain * 0.9 + 0.05);
	}
	return g * 0.1;
}

void fragment() {
	vec2 p = wpos.xz;
	float n = wp_noise(p * 0.21) * 0.58 + wp_noise(p * 0.57 + 3.7) * 0.3 + wp_noise(p * 1.9 + 9.1) * 0.12;
	float thr = mix(0.82, 0.5, wet);
	float aa = fwidth(n) * 1.5 + 0.004;
	float m = smoothstep(thr - aa, thr + 0.03 + aa, n) * smoothstep(0.25, 0.65, wet);
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to = wpos - cam;
	float dist = length(to);
	m *= 1.0 - smoothstep(far_fade * 0.6, far_fade, dist);
	if (m < 0.003) {
		discard;
	}
	vec2 sl = rain > 0.02 ? ripples(p, TIME) : vec2(0.0);
	vec3 N = normalize(vec3(sl.x, 1.0, sl.y));
	vec3 V = to / max(dist, 0.001);
	vec3 R = reflect(V, N);
	R.y = max(R.y, 0.0);
	// the sky as it really is now, and a low skyline of the buildings across the street
	vec3 s = mix(sky_hor, sky_top, smoothstep(0.0, 0.7, R.y));
	float az = atan(R.z, R.x) * 9.0;
	float cell = floor(az);
	float bh = 0.03 + 0.2 * wp_hash(vec2(cell, 1.3)) * wp_hash(vec2(cell, 8.7));
	// soft-edged and close to the sky's own tone, so a drop ring never flips a pixel to a dark wall
	float bmask = 1.0 - smoothstep(bh - 0.04, bh + 0.02, R.y);
	float lum = dot(sky_hor, vec3(0.333));
	vec3 bc = mix(vec3(0.32, 0.34, 0.37), vec3(0.45, 0.42, 0.38), wp_hash(vec2(cell, 4.1))) * (0.35 + 0.65 * lum);
	bc = mix(bc, sky_hor, 0.35);
	s = mix(s, bc, bmask * 0.85);
	float grey = dot(s, vec3(0.333));
	s = mix(s, vec3(grey), overcast * 0.5);
	float fres = 0.3 + 0.7 * pow(1.0 - clamp(-V.y, 0.0, 1.0), 5.0);
	ALBEDO = s * sky_k * mix(0.7, 1.0, fres);
	ALPHA = m * mix(0.75, 0.95, fres);
}
