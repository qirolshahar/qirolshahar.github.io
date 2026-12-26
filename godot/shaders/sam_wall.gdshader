shader_type spatial;
render_mode unshaded, shadows_disabled;
// Walls of houses as pictures: every wall that is not on a street, and the street fronts from afar.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2DArray front : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_light : filter_linear_mipmap, repeat_disable;       // r: sun, g: open sky, b: lamps
uniform sampler2D wall_lamp : filter_linear_mipmap, repeat_disable;
varying vec3 wp;
varying vec4 haze;
varying vec3 nw;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	int l = int(COLOR.a * 255.0 + 0.5);
	vec4 t = texture(front, vec3(UV.x, 1.0 - UV.y, float(l)));
	vec3 li = vec3(texture(wall_light, UV2).rg, 0.0);
	if (lamp_c.r > 0.001) li.b = texture(wall_lamp, UV2).r;
	li.gb *= li.gb * 2.0;
	li.g = 0.20 + 0.80 * li.g;
	vec3 base = dec(t.rgb) * mix(COLOR.rgb, vec3(1.0), smoothstep(0.02, 0.30, t.a));      // the paint of the house, not of its windows
	if (UV.y < -0.002) {                             // the footing of a house on a slope: courses of cut stone
		vec2 q = vec2(UV.x * 6.0, UV.y * 6.0) / vec2(0.62, 0.31);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		vec2 w = fwidth(q);
		float near = 1.0 - smoothstep(0.15, 0.6, max(w.x, w.y));
		vec2 e = smoothstep(vec2(0.0), vec2(0.03, 0.06) + w, f) * smoothstep(vec2(0.0), vec2(0.03, 0.06) + w, 1.0 - f);
		float r = rnd(floor(q));
		float fine = rnd(floor(q * vec2(26.0, 13.0))) - 0.5;
		vec3 stone = mix(vec3(0.235, 0.215, 0.180), vec3(0.330, 0.300, 0.250), mix(0.5, r, near)) * (1.0 + 0.16 * fine * near);
		base = mix(stone, vec3(0.120, 0.112, 0.098), (1.0 - e.x * e.y) * near * 0.8);
		t.a = 0.0;
	}
	float nl = max(dot(nw, to_sun), 0.0) / to_sun.y;
	vec3 col = base * (sun_c * (li.r * nl) + sky_c * li.g + lamp_c * li.b);
	bool sign = l < 8;                               // a sign that shines after dark
	bool shop = sign || (l > 8 && l < 14);           // lit inside by day too
	float row = fract(1.0 - UV.y);
	if (night > 0.0 && sign && t.a < 0.02) col += base * night * 0.9 * step(0.115, row) * step(row, 0.27);
	if (t.a > 0.02) {
		vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
		vec3 rd = reflect(-look, nw);
		float fr = 0.10 + 0.55 * pow(1.0 - max(dot(look, nw), 0.0), 4.0);
		// from the street a window shows the houses and trees across: dark below, sky above
		vec3 seen_ = mix(sky_c * vec3(0.10, 0.10, 0.085), sky_of(rd), smoothstep(0.02, 0.30, rd.y)) * (0.35 + 0.65 * min(li.g * 1.6, 1.0));
		vec3 gl = base * 0.45 * sky_c * li.g + seen_ * fr;
		shop = shop || (l == 8 && row > 0.62);
		if (shop) gl += base * vec3(0.34, 0.31, 0.25) * (0.75 + 0.5 * night);
		if (night > 0.0 && !shop) {
			vec2 c = floor(wp.xz * 0.31 + nw.zx * 3.1) + floor(wp.y * 0.31) * 7.3;
			float r = fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
			gl += step(0.62, r) * night * mix(vec3(0.86, 0.53, 0.24), vec3(0.30, 0.33, 0.35), step(0.93, r)) * (0.78 + 0.22 * sin((wp.x + wp.z) * 21.0)) * (0.25 + 0.5 * fract(r * 17.0));
		}
		col = mix(col, gl, t.a);
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
