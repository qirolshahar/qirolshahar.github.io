shader_type spatial;
render_mode unshaded, shadows_disabled;
// The traffic lights (scripts/signals.gd): painted steel under the city's worked-out light, lamps of LEDs, the seconds that
// are left in the lamp's own colour. Green 13 s, its last three blink; amber 3 s, blinks; red till the others are through.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D sun_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
uniform float clock = 0.0;
varying vec3 wp;
varying vec4 haze;
varying vec3 li;
varying vec3 nw;
varying flat float code;
varying flat vec4 own;                                // ground height, half of the lights, the crossing's own time, the arm's reach
varying flat float t_;

const vec3 RED = vec3(1.0, 0.035, 0.015);
const vec3 AMBER = vec3(1.0, 0.50, 0.02);
const vec3 GREEN = vec3(0.01, 0.95, 0.42);

void vertex() {
	own = INSTANCE_CUSTOM;
	VERTEX.x -= UV2.x * own.w;                         // out along the arm
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = normalize(mat3(MODEL_MATRIX) * NORMAL);
	code = COLOR.a * 255.0;
	t_ = mod(clock + own.z + (own.y > 0.5 ? 18.0 : 0.0), 36.0);
	float h = clamp(wp.y - own.x, 0.0, 12.0);
	vec2 m = (wp.xz - sun_was.xz / sun_was.y * h - area.xy) / area.zw;
	float sun = day_air(textureLod(sun_map, m, 1.0).r, wp, vec3(0.0, 0.3, 0.0), CAMERA_POSITION_WORLD);
	vec2 a = textureLod(amb_map, (wp.xz - area.xy) / area.zw, 1.0).rg;
	a *= a * 2.0;
	float up = 0.5 + 0.5 * nw.y;
	li = sun_c * (sun * max(dot(nw, to_sun), 0.0) / to_sun.y) + sky_c * (corner(a.r) * (0.35 + 0.65 * up)) + thrown() + lamp_c * (a.g * mix(0.5, 1.0, up) * smoothstep(9.0, 4.0, h));
	haze = air(wp, CAMERA_POSITION_WORLD);
}

float bar(vec2 p, vec2 a, vec2 b) {                    // how far from one stroke of a figure
	vec2 q = p - a, d = b - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0));
}
float figure(vec2 p, int n) {                          // seven strokes; p within -0.5..0.5 by -1..1
	int m = n == 0 ? 63 : n == 1 ? 6 : n == 2 ? 91 : n == 3 ? 79 : n == 4 ? 102 : n == 5 ? 109 : n == 6 ? 125 : n == 7 ? 7 : n == 8 ? 127 : 111;
	vec2 a = vec2(-0.42, 0.84), b = vec2(0.42, 0.84), c = vec2(0.42, 0.0), d = vec2(0.42, -0.84), e = vec2(-0.42, -0.84), f = vec2(-0.42, 0.0);
	float r = 9.0;
	if ((m & 1) != 0) r = min(r, bar(p, a, b));
	if ((m & 2) != 0) r = min(r, bar(p, b, c));
	if ((m & 4) != 0) r = min(r, bar(p, c, d));
	if ((m & 8) != 0) r = min(r, bar(p, d, e));
	if ((m & 16) != 0) r = min(r, bar(p, e, f));
	if ((m & 32) != 0) r = min(r, bar(p, f, a));
	if ((m & 64) != 0) r = min(r, bar(p, f, c));
	return r;
}
float leds(vec2 p, float n, float w) {                 // the dots a lamp is made of; from afar one plain glow
	vec2 q = p * n;
	float d = length(fract(q) - 0.5);
	return mix(smoothstep(0.52, 0.22, d) * 1.5, 0.85, clamp(w * n * 1.6, 0.0, 1.0));
}
float man(vec2 p, bool walks) {
	float r = length(p - vec2(0.0, 0.66)) - 0.17;
	r = min(r, bar(p, vec2(0.0, 0.36), vec2(0.0, -0.10)) - 0.15);
	if (walks) {
		r = min(r, bar(p, vec2(0.0, -0.1), vec2(0.34, -0.80)) - 0.09);
		r = min(r, bar(p, vec2(0.0, -0.1), vec2(-0.32, -0.80)) - 0.09);
		r = min(r, bar(p, vec2(0.0, 0.34), vec2(0.38, 0.0)) - 0.07);
		r = min(r, bar(p, vec2(0.0, 0.34), vec2(-0.36, -0.02)) - 0.07);
	} else {
		r = min(r, bar(p, vec2(-0.09, -0.1), vec2(-0.09, -0.80)) - 0.085);
		r = min(r, bar(p, vec2(0.09, -0.1), vec2(0.09, -0.80)) - 0.085);
		r = min(r, bar(p, vec2(-0.24, 0.32), vec2(-0.24, -0.14)) - 0.06);
		r = min(r, bar(p, vec2(0.24, 0.32), vec2(0.24, -0.14)) - 0.06);
	}
	return r;
}

void fragment() {
	int c = int(code + 0.5);
	vec3 base = dec(COLOR.rgb);
	vec3 glow = vec3(0.0);
	float shine = c == 230 ? 0.22 : 0.05;
	float px = fwidth(UV.y);
	bool green = t_ < 13.0, amber = t_ >= 13.0 && t_ < 16.0;
	float wink = green ? (t_ < 10.0 ? 1.0 : step(fract(t_), 0.55)) : amber ? step(fract(t_ * 2.0), 0.6) : 1.0;
	vec3 now = green ? GREEN : amber ? AMBER : RED;
	if (c == 96 || c == 64 || c == 32) {
		float r = length(UV) * 1.08;
		if (r > 1.0) discard;
		float on = c == 32 ? (green ? wink : 0.0) : c == 64 ? (amber ? wink : 0.0) : (green || amber ? 0.0 : 1.0);
		vec3 lamp = c == 32 ? GREEN : c == 64 ? AMBER : RED;
		float d = leds(UV, 6.0, px);
		glow = (lamp * (2.2 + 1.6 * d) + vec3(0.30) * d * smoothstep(0.9, 0.2, r)) * on * smoothstep(1.0, 0.90, r);
		base = mix(lamp * 0.05 + 0.02, vec3(0.01), smoothstep(0.88, 0.96, r));
		shine = 0.12;
	} else if (c == 200) {
		// the seconds: two figures of LEDs
		float left = green ? 13.0 - t_ : 36.0 - t_;
		int s = int(ceil(left));
		vec2 p = UV * vec2(1.19, 1.0) * 1.22;
		float r = 9.0;
		if (s >= 10) {
			r = min(figure(p + vec2(0.72, 0.0), s / 10), figure(p - vec2(0.72, 0.0), s % 10));
		} else {
			r = figure(p, s);
		}
		float w = mix(0.15, 0.10, clamp(px * 8.0, 0.0, 1.0));       // (from afar thinner, or the figures run into one another)
		float on = smoothstep(w + max(px * 0.8, 0.03), w - 0.02, r) * (amber ? 0.0 : 1.0);
		glow = now * on * (1.8 + 1.4 * leds(UV, 15.0, px)) * mix(0.45, 1.0, wink);
		base = vec3(0.012);
		shine = 0.10;
	} else if (c == 201) {
		glow = now * wink * 2.4;
		base = vec3(0.05);
	} else if (c == 97 || c == 33 || c == 202) {
		// those who cross may go in the first part of the time the cars before them stand (as RoadNet.walk_ok says)
		float u = mod(clock + own.z + (own.y > 0.5 ? 0.0 : 18.0), 36.0);         // (the other half's time)
		bool go = u < 11.0;
		float left = go ? 11.0 - u : 36.0 - u;
		vec3 k = go ? GREEN : RED;
		float f = go && u > 8.0 ? step(fract(u), 0.55) : 1.0;
		float d = leds(UV, 9.0, px);
		if (c == 202) {
			int s = int(ceil(left));
			vec2 p = UV * vec2(1.22, 1.0) * 1.3;
			float r = s >= 10 ? min(figure(p + vec2(0.66, 0.0), s / 10), figure(p - vec2(0.66, 0.0), s % 10)) : figure(p, s);
			glow = k * smoothstep(0.17 + px, 0.13, r) * 2.8;
		} else {
			float r = man(UV, c == 33);
			glow = COLOR.rgb * smoothstep(0.03 + px, -0.02, r) * (1.6 + 1.6 * d) * ((c == 33) == go ? f : 0.0);
		}
		base = vec3(0.012);
	}
	vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 col = base * li + glow;
	float fr = shine + (1.0 - shine) * pow(1.0 - max(dot(look, nw), 0.0), 5.0);
	col = mix(col, sky_of(reflect(-look, nw)) * (1.0 - 0.9 * night), fr * (c == 230 ? 0.55 : 0.25) * (1.0 - clamp(dot(glow, vec3(1.0)), 0.0, 1.0)));
	ALBEDO = seen(col * mix(haze.a, 1.0, clamp(dot(glow, vec3(0.5)), 0.0, 1.0)) + haze.rgb * (1.0 - 0.6 * clamp(dot(glow, vec3(0.5)), 0.0, 1.0)), OUTPUT_IS_SRGB);
}
