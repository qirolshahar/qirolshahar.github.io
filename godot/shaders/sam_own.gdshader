shader_type spatial;
render_mode unshaded, shadows_disabled;
// The two underpasses on the station road and the station itself: every face has its own strip in a picture of light
// worked out in Blender (red the sun, green the sky, blue their own lamps). COLOR.r says what the face is made of.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable;      // the photographed concrete of the river bridge
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float size[26];
uniform float burns = 1.0;                             // 1: its lamps burn day and night
varying vec3 wp;
varying vec4 haze;
varying float lay;
varying vec3 nw;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lay = COLOR.r * 255.0;
	nw = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD);
}

float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// joints between slabs of a wall: 0 in the joint .. 1 on the slab; z: a number of its own for each slab
vec3 slabs(vec2 uv, vec2 s, float gap, float shift) {
	float row = floor(uv.y / s.y);
	vec2 q = vec2(uv.x / s.x + shift * mod(row, 2.0), uv.y / s.y);
	vec2 f = abs(fract(q) - 0.5) * s;
	vec2 w = fwidth(uv) * 0.7 + 0.001;
	vec2 e = smoothstep(vec2(gap) - w, vec2(gap) + w, s * 0.5 - f);
	return vec3(min(e.x, e.y), rnd(vec2(floor(q.x), row)), 1.0 - smoothstep(0.15, 0.7, max(w.x / s.x, w.y / s.y)));
}

void fragment() {
	int l = int(lay + 0.5);
	vec3 base = vec3(1.0);
	float micro = 1.0;
	float gl = 0.03;
	vec3 shine = vec3(0.0);
	float v = texture(noise, (wp.xz + wp.yy * 0.7) * 0.021).r;
	float v2 = texture(noise, (wp.xz + wp.yy * 1.3) * 0.19).r;
	vec3 look = CAMERA_POSITION_WORLD - wp;
	float d = length(look);
	look /= d;
	vec3 n = normalize(nw);
	float up = n.y;
	vec3 lm = texture(light_map, UV2).rgb;
	float lit = max(burns, smoothstep(0.25, 0.7, night));
	if (l < 100) {
		vec4 t = texture(tex, vec3(UV / size[l], float(l)));
		base = dec(t.rgb) * COLOR.gba * (l < 2 ? 0.93 + 0.14 * v : 0.82 + 0.36 * v);
		micro = mix(1.0, t.a * 2.0, clamp(1.3 - d / 60.0, 0.0, 1.0));
		if (l < 4) base = mix(base, vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(0.90, 0.99, 1.13), 0.85) * 0.84;      // (as in sam_ground: the bridge's asphalt is the street's)
		if (l == 13) gl = 0.10;
		if (l == 7) base = mix(base, vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(0.90, 1.08, 0.58), 0.38) * vec3(0.66, 0.78, 0.68);
		if (l == 17) {
			// the canal: quick, clouded water, it carries the sky
			vec2 r = texture(noise, wp.xz * 0.23 + TIME * vec2(0.055, 0.018)).rg - texture(noise, wp.zx * 0.31 + TIME * vec2(0.012, 0.043)).rg;
			n = normalize(vec3(r.x * 0.30, 1.0, r.y * 0.30));
			base = mix(vec3(0.034, 0.062, 0.050), vec3(0.075, 0.095, 0.070), v2);
			gl = 0.62;
		}
	} else if (l == 100) {
		// polished slabs, a dark plinth, a band of blue and turquoise tiles at the height of the eye
		vec3 s = slabs(UV + vec2(0.0, 0.06), vec2(1.2, 0.72), 0.004, 0.0);
		base = mix(vec3(0.55, 0.50, 0.41), vec3(0.63, 0.59, 0.50), s.y) * (0.88 + 0.24 * v2) * mix(1.0, mix(0.45, 1.0, s.x), s.z) * 0.74;
		gl = 0.09;
		if (UV.y < 0.60) {
			base = vec3(0.115, 0.105, 0.10) * (0.8 + 0.4 * v2);
		} else if (UV.y > 2.10 && UV.y < 2.82) {
			vec2 q = UV - vec2(0.0, 2.10);
			vec3 k = slabs(q, vec2(0.12, 0.12), 0.003, 0.0);
			vec2 c = abs(fract(q / 0.72) - 0.5) * 2.0;
			float star = max(c.x + c.y, max(c.x, c.y) * 1.42);
			float edge = min(q.y, 0.72 - q.y);
			vec3 t = star < 0.40 ? vec3(0.80, 0.78, 0.70) : star < 0.78 ? vec3(0.015, 0.10, 0.36) : star < 0.95 ? vec3(0.80, 0.78, 0.70) : vec3(0.02, 0.33, 0.36);
			t = mix(t, vec3(0.012, 0.07, 0.28), step(edge, 0.05));
			base = t * (0.80 + 0.40 * k.y) * mix(1.0, mix(0.55, 1.0, k.x), k.z);
			gl = 0.14;
		}
	} else if (l == 101 || l == 108) {
		// poured concrete as it was photographed, with the runs of old rain
		base = dec(texture(stuff, vec3(UV / 3.0, 0.0)).rgb) * 1.06 * COLOR.gba * (0.80 + 0.40 * v) * (0.90 + 0.20 * v2);
		if (abs(nw.y) < 0.5) base *= 1.0 - 0.34 * smoothstep(0.46, 0.72, texture(noise, vec2(UV.x * 0.21, UV.y * 0.02)).r);
		if (l == 108) {
			float r = abs(fract(UV.x / 0.42) - 0.5) * 2.0;      // the flutes of the columns
			base *= mix(1.0, 0.72 + 0.36 * smoothstep(0.0, 0.75, r), 1.0 - smoothstep(0.1, 0.5, fwidth(UV.x) / 0.42)) * 1.25;
		} else {
			vec3 s = slabs(UV, vec2(3.0, 1.5), 0.005, 0.0);
			base *= mix(1.0, mix(0.72, 1.0, s.x), s.z * 0.8);
		}
	} else if (l == 102) {
		base = vec3(0.6);
		shine = vec3(1.0, 0.95, 0.84) * mix(0.35, 2.6, lit);
	} else if (l == 111) {
		// zinc on steel: dull, clouded, a little rust where the bolts are
		base = vec3(0.60) * COLOR.gba * (0.78 + 0.30 * v + 0.18 * v2);
		base = mix(base, vec3(0.17, 0.085, 0.045), smoothstep(0.62, 0.80, texture(noise, vec2(UV.x * 0.31, UV.y * 0.9)).r) * 0.45);
		gl = 0.16;
	} else if (l == 112) {
		// broken stone, sleepers of concrete lying in it (UV: metres along, metres from the middle)
		float st = texture(noise, wp.xz * 1.7).r * 0.6 + texture(noise, wp.zx * 4.3).r * 0.4;
		float near = clamp(1.2 - d / 70.0, 0.0, 1.0);
		base = mix(vec3(0.17, 0.155, 0.14), vec3(0.17, 0.155, 0.14) * (0.35 + 1.3 * st), near) * (0.80 + 0.40 * v);
		float o = abs(abs(UV.y) - 2.05);
		vec2 w = fwidth(UV) + 0.001;
		float bed = (1.0 - smoothstep(1.32 - w.y, 1.32 + w.y, o)) * step(0.5, up);
		float f = abs(fract(UV.x / 0.6) - 0.5) * 0.6;
		float tie = mix(1.0 - smoothstep(0.125 - w.x * 0.7, 0.125 + w.x * 0.7, f), 0.42, smoothstep(0.15, 0.6, w.x));
		base = mix(base, vec3(0.34, 0.325, 0.295) * (0.75 + 0.5 * v2), tie * bed * 0.85);
		base *= mix(1.0, 0.62 + 0.38 * smoothstep(0.0, 0.5, abs(o - 0.76)), bed);      // rust and oil along the rails
	} else if (l == 104) {
		vec3 s = slabs(UV, vec2(0.62, 0.30), 0.004, 0.5);
		base = vec3(0.66, 0.65, 0.62) * COLOR.gba * (0.86 + 0.26 * s.y) * (0.88 + 0.24 * v2) * mix(1.0, mix(0.62, 1.0, s.x), s.z);
	} else if (l == 105) {
		vec3 k = slabs(UV, vec2(0.16, 0.16), 0.005, 0.0);
		vec2 q = vec2(abs(UV.x), UV.y);
		vec2 c = abs(fract(vec2(UV.x / 1.12 + 0.5, UV.y / 1.12)) - 0.5) * 2.0;
		float star = max(c.x + c.y, max(c.x, c.y) * 1.42);
		base = mix(vec3(0.015, 0.30, 0.30), vec3(0.03, 0.44, 0.42), k.y);
		if (star < 0.62) base = star < 0.26 ? vec3(0.62, 0.64, 0.58) : star < 0.50 ? vec3(0.012, 0.09, 0.32) : vec3(0.62, 0.64, 0.58);
		base *= mix(1.0, mix(0.6, 1.0, k.x), k.z) * (0.86 + 0.28 * v2);
		gl = 0.16;
	} else if (l == 106) {
		// tall panes between thin white bars; by night the hall behind them is lit
		vec2 s = vec2(1.79, 1.55);
		vec2 f = abs(fract(UV / s) - 0.5) * s;
		vec2 w = fwidth(UV) * 0.7 + 0.001;
		vec2 e = smoothstep(vec2(0.045) - w, vec2(0.045) + w, s * 0.5 - f);
		float pane = min(e.x, e.y);
		base = mix(vec3(0.62), vec3(0.030, 0.045, 0.055), pane);
		float in_ = smoothstep(0.0, 1.0, UV.y / 9.0);
		shine = pane * mix(vec3(0.020, 0.022, 0.022), vec3(0.95, 0.72, 0.42) * (0.35 + 0.55 * in_ + 0.25 * rnd(floor(UV / s))), smoothstep(0.25, 0.7, night) * 0.75);
		gl = 0.55 * pane;
	} else if (l == 107) {
		vec2 q = UV;
		float r = length(q);
		base = vec3(0.012, 0.014, 0.022);
		float a = atan(q.x, q.y);
		float tick = abs(fract(a / 6.2831853 * 12.0 + 0.5) - 0.5) / 12.0 * 6.2831853 * r;
		float white = step(tick, 0.035) * step(0.74, r) * step(r, 0.98);
		white = max(white, smoothstep(0.03, 0.02, abs(r - 1.06)));
		vec2 h = vec2(sin(5.27), cos(5.27)), m = vec2(sin(1.05), cos(1.05));      // ten past ten, as in every clockmaker's window
		white = max(white, step(abs(q.x * h.y - q.y * h.x), 0.050) * step(0.0, dot(q, h)) * step(dot(q, h), 0.50));
		white = max(white, step(abs(q.x * m.y - q.y * m.x), 0.032) * step(0.0, dot(q, m)) * step(dot(q, m), 0.80));
		white = max(white, step(1.52, abs(q.x) + abs(q.y)));
		base = mix(base, vec3(0.75), white);
		shine = vec3(0.75, 0.80, 0.85) * white * smoothstep(0.25, 0.7, night) * 0.8;
	} else if (l == 109) {
		base = vec3(0.012, 0.13, 0.52);
		shine = vec3(0.02, 0.20, 0.95) * smoothstep(0.25, 0.7, night) * 1.3;
	} else if (l == 110) {
		base = vec3(0.70) * COLOR.gba;
	} else {
		base = COLOR.gba * 0.8 * (0.86 + 0.28 * v2);
	}
	float sun = lm.r / 0.6;
	if (turned > 0.0) sun = mix(sun, max(dot(n, to_sun), 0.0) / to_sun.y * sun_in_air(wp, n, CAMERA_POSITION_WORLD), turned);
	vec2 a = lm.gb;
	a *= a * 2.0;
	vec3 cs = vec3(1.0, 1.0, 0.0);
	if (d < 140.0 && l < 100) cs = car_shade(wp);
	sun *= cs.x;
	a *= cs.y;
	if (wet > 0.0 && up > 0.6) base *= mix(1.0, 0.60, wet * smoothstep(0.02, 0.2, a.r));
	// (lamps under a roof burn day and night; those in the open are the street's own)
	vec3 own = burns > 0.5 ? vec3(1.0, 0.90, 0.74) * (a.g * 0.50) : lamp_c * a.g;
	vec3 col = base * (sun_c * (sun * micro) + sky_c * a.r + own + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps)) + shine;
	float fr = gl * (0.10 + 0.90 * pow(1.0 - max(dot(look, n), 0.0), 4.0)) * (l == 106 ? 1.5 : 1.0);
	if (wet > 0.0 && up > 0.6) fr = max(fr, wet * 0.25 * smoothstep(0.02, 0.2, a.r) * pow(1.0 - max(dot(look, n), 0.0), 3.0));
	vec3 rd = reflect(-look, n);
	col = mix(col, sky_of(rd) * min(a.r * 1.3, 1.0) + own * 0.22, clamp(fr, 0.0, 0.85));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
