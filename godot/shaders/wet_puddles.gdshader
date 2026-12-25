shader_type spatial;
// Wet roads: drawn as a second pass over the asphalt while the roads are wet.
// v75: the water mirrors what is really there. A small reflection camera (scripts/mirror.gd) renders the city
// as seen in the road under the player; this pass looks that picture up at its own spot on the screen. Standing
// water (patches, more and bigger the wetter the road) is a clear mirror, wobbled by drop rings while it rains;
// the rest of the wet asphalt shows a soft, stretched reflection that grows toward the horizon, as wet roads do
// (lamps and lit windows draw long streaks toward you at night). Where the picture doesn't fit (a road on
// another slope than the one under the player, far away, or the mirror off) the water falls back to the sky's
// own colours and a low skyline.
render_mode blend_mix, depth_draw_never, unshaded, cull_back, shadows_disabled;

uniform float wet = 0.0;        // 0..1 how wet the road is
uniform float rain = 0.0;       // 0..1 how hard it rains now (ripples, splashes)
uniform float sky_k = 1.0;      // how bright the mirrored sky is (dims at night)
uniform float overcast = 0.0;   // grey the mirrored sky
uniform vec3 sky_top : source_color = vec3(0.3, 0.48, 0.74);   // the real sky's colours, from the sky material
uniform vec3 sky_hor : source_color = vec3(0.64, 0.7, 0.74);
uniform float far_fade = 180.0;
uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;
uniform float mirror_on = 0.0;  // 1 while the reflection camera is drawing
uniform vec3 plane_n = vec3(0.0, 1.0, 0.0);   // the road plane that picture was made for
uniform float plane_d = 0.0;
uniform float mirror_far = 160.0;

uniform bool city = false;     // Samarkand's ground: water stands on its paved parts only (the kind is in the colour)
varying flat float lay;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	lay = COLOR.r * 255.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float wp_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float wp_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(wp_hash(i), wp_hash(i + vec2(1.0, 0.0)), u.x), mix(wp_hash(i + vec2(0.0, 1.0)), wp_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// rings spreading from rain drops: a small slope to tilt the mirror by, and the bright hit of each new drop
vec3 ripples(vec2 p, float t) {
	vec2 g = vec2(0.0);
	float crown = 0.0;
	for (int l = 0; l < 3; l++) {
		vec2 q = p * (l == 0 ? 2.1 : (l == 1 ? 3.3 : 4.7)) + float(l) * 7.31;
		vec2 c = floor(q);
		vec2 f = fract(q);
		float h = wp_hash(c + float(l) * 19.7);
		vec2 o = vec2(wp_hash(c + 3.1), wp_hash(c + 5.7)) * 0.6 + 0.2;
		float ph = fract(t * (1.1 + 0.7 * h) + h * 9.0);
		vec2 d = f - o;
		float r = length(d);
		float front = ph * 0.42;
		float live = step(h, rain * 0.95 + 0.03);
		float ring = sin((r - front) * 60.0) * exp(-abs(r - front) * 26.0) * (1.0 - ph);
		g += (r > 0.0001 ? d / r : vec2(0.0)) * ring * live;
		crown += live * (1.0 - smoothstep(0.0, 0.035, r)) * (1.0 - smoothstep(0.0, 0.12, ph));
	}
	return vec3(g * 0.12, crown);
}

vec3 sky_guess(vec3 R) {
	vec3 s = mix(sky_hor, sky_top, smoothstep(0.0, 0.7, R.y));
	float az = atan(R.z, R.x) * 9.0;
	float cell = floor(az);
	float bh = 0.03 + 0.2 * wp_hash(vec2(cell, 1.3)) * wp_hash(vec2(cell, 8.7));
	float bmask = 1.0 - smoothstep(bh - 0.04, bh + 0.02, R.y);
	float lum = dot(sky_hor, vec3(0.333));
	vec3 bc = mix(vec3(0.32, 0.34, 0.37), vec3(0.45, 0.42, 0.38), wp_hash(vec2(cell, 4.1))) * (0.35 + 0.65 * lum);
	bc = mix(bc, sky_hor, 0.35);
	s = mix(s, bc, bmask * 0.85);
	float grey = dot(s, vec3(0.333));
	return mix(s, vec3(grey), overcast * 0.5) * sky_k;
}

void fragment() {
	if (city && (wnrm.y < 0.9 || abs(lay - 7.5) < 1.0 || lay > 16.5)) discard;
	vec2 p = wpos.xz;
	float n = wp_noise(p * 0.21) * 0.58 + wp_noise(p * 0.57 + 3.7) * 0.3 + wp_noise(p * 1.9 + 9.1) * 0.12;
	float thr = mix(0.82, 0.5, wet);
	float aa = fwidth(n) * 1.5 + 0.004;
	float m = smoothstep(thr - aa, thr + 0.03 + aa, n) * smoothstep(0.25, 0.65, wet);
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to = wpos - cam;
	float dist = length(to);
	vec3 V = to / max(dist, 0.001);
	// does the reflection picture fit here: on the same plane, near enough
	float off = abs(dot(plane_n, wpos) - plane_d);
	float fit = mirror_on * (1.0 - smoothstep(0.12, 0.5, off)) * smoothstep(0.985, 0.998, dot(normalize(wnrm), plane_n))
		* (1.0 - smoothstep(mirror_far * 0.7, mirror_far, dist));
	// the thin water film over all the wet asphalt: a mirror that grows at a glancing look
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(-V.y, 0.0, 1.0), 5.0);
	float film = smoothstep(0.1, 0.6, wet) * fres * (0.52 + 0.37 * smoothstep(0.24,0.61,n)) * fit;
	m *= 1.0 - smoothstep(far_fade * 0.6, far_fade, dist);
	vec3 rp = rain > 0.02 ? ripples(p, TIME) : vec3(0.0);
	float hit = clamp(rp.z * rain * 0.8 * smoothstep(0.1, 0.5, wet), 0.0, 1.0) * (1.0 - smoothstep(25.0, 45.0, dist));
	if (m < 0.003 && film < 0.004 && hit < 0.003) {
		discard;
	}
	vec3 N = normalize(vec3(rp.x, 1.0, rp.y));
	vec3 R = reflect(V, N);
	R.y = max(R.y, 0.0);
	vec2 muv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y);
	// the standing water: a clear mirror, shaken by the drop rings
	vec3 pud = sky_guess(R);
	if (fit > 0.001) {
		vec3 mir = texture(mirror_tex, clamp(muv + rp.xy * vec2(-0.22, 0.12), vec2(0.001), vec2(0.999))).rgb;
		pud = mix(pud, mir, fit);
	}
	float pf = 0.35 + 0.65 * pow(1.0 - clamp(-V.y, 0.0, 1.0), 4.0);
	vec3 col = pud * mix(0.72, 1.0, pf);
	// Break up the mirror with fine asphalt grain around the edges of pools.
	float grain = wp_noise(p*17.0) * (1.0 - smoothstep(9.0,24.0,dist));
	float a = m * mix(0.68, 0.94, pf) * (1.0 - grain * 0.28);
	// the film: the same picture smeared up and down the screen, as a wet road stretches a light into a streak
	if (film > 0.004) {
		vec3 acc = vec3(0.0);
		float wsum = 0.0;
		for (int i = -4; i <= 4; i++) {
			float w = 1.0 - abs(float(i)) / 5.0;
			acc += texture(mirror_tex, clamp(muv + vec2(rp.x * -0.1, float(i) * 0.011), vec2(0.001), vec2(0.999))).rgb * w;
			wsum += w;
		}
		vec3 fl = acc / wsum;
		// bright lights keep their strength in the smear, dull walls fade into the road
		float b = dot(fl, vec3(0.333));
		float fa=clamp(film*(0.56+0.78*smoothstep(0.10,0.63,b)),0.0,0.93);
		fl*=1.0+0.28*smoothstep(0.21,0.64,b);
		col = mix(fl, col, a / max(a + fa * (1.0 - a), 0.001));
		a = a + fa * (1.0 - a);
	}
	// fresh drops flash where they hit
	col = mix(col, vec3(0.62, 0.65, 0.7) * (0.35 + 0.65 * sky_k), clamp(hit / max(a + hit, 0.001), 0.0, 1.0) * 0.6);
	a = max(a, hit);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
