shader_type spatial;
render_mode unshaded, shadows_disabled;
// Walls of houses as pictures: every wall that is not on a street, and the street fronts from afar.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_house.gdshaderinc"
uniform vec2 tile_m[64];                               // how large every picture is, metres
uniform vec2 tile_room[64];                            // which rooms may be behind its shop windows
uniform sampler2DArray front : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_light : filter_linear_mipmap, repeat_disable;       // r: sun, g: open sky, b: lamps
uniform sampler2D wall_lamp : filter_linear_mipmap, repeat_disable;
varying vec3 wp;
varying vec4 haze;
varying vec3 nw;
varying vec3 paint;
float rnd(vec2 p) { return dice(p); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = NORMAL;
	paint = pow(COLOR.rgb * 1.5, vec3(2.2));      // (the paint is given as the eye sees it, the light is reckoned as it is)
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	int l = int(COLOR.a * 255.0 + 0.5);
	int code = l / 64;
	l -= code * 64;
	float house = house_no(COLOR.rgb * 1.5);
	vec4 t = texture(front, vec3(UV.x, 1.0 - UV.y, float(l)));
	vec3 li = vec3(texture(wall_light, UV2).rg, 0.0);
	if (lamp_c.r > 0.001) li.b = texture(wall_lamp, UV2).r;
	li.gb *= li.gb * 2.0;
	li.g = corner(li.g);
	vec3 base = dressed(dec(t.rgb), paint, texture(trim, vec3(UV.x, 1.0 - UV.y, float(l))).rgb, t.a, l, code, house);
	vec3 side = normalize(vec3(nw.z, 0.0, -nw.x) + vec3(1e-5, 0.0, 0.0));
	vec2 at_ = vec2(UV.x, UV.y) * tile_m[l];
	base = mix(weather(base, dot(wp.xz, side.xz), at_.y, house, 1.0, 1.0), base, smoothstep(0.02, 0.30, t.a));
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
	li.r = day_air(li.r, wp, nw, CAMERA_POSITION_WORLD);
	float nl = max(dot(nw, to_sun), 0.0) / to_sun.y;
	vec3 col = base * (sun_c * (li.r * nl) + sky_c * BOUNCE * li.g + thrown() + lamp_c * li.b);
	bool sign = l < 8;                               // a sign that shines after dark
	bool shop = sign || (l > 8 && l < 14);           // lit inside by day too
	float row = fract(1.0 - UV.y);
	if (night > 0.0 && sign && t.a < 0.02) col += base * night * 0.16 * step(0.115, row) * step(row, 0.27);
	if (t.a > 0.02) {
		vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
		vec3 into = vec3(dot(-look, side), -look.y, max(dot(look, nw), 0.0));
		vec2 no = floor(vec2(UV.x, UV.y));
		vec2 in_ = vec2(UV.x, UV.y) - no;
		vec4 w = textureLod(panes, vec3(in_.x, 1.0 - in_.y, float(l)), 0.0);
		bool one = w.y > w.x;
		vec2 lo = one ? w.xz : vec2(0.0);
		vec2 hi = one ? w.yw : vec2(1.0);
		float seed = dice(floor(vec2(lo.x * 91.0 + float(l), lo.y * 53.0) + 0.5) + no * 3.0 + floor(house * 64.0 + 0.5));
		float fr = 0.085 + 0.62 * pow(1.0 - into.z, 4.0);
		vec3 across = mirrored_street(look, nw, side, at_, seed, li.g);
		vec3 gl;
		shop = (shop && l != 11) || (l == 8 && row > 0.62) || (l == 11 && row > 0.5);
		if (shop) {
			gl = shop_behind(vec2((in_.x - (lo.x + hi.x) * 0.5) * tile_m[l].x, in_.y * tile_m[l].y - 1.65), into, tile_room[l].x + floor(fract(house * 7.7 + lo.x * 3.1 + no.x * 0.37) * tile_room[l].y));
			gl *= vec3(0.40, 0.385, 0.35) * (1.0 + 1.1 * night);
		} else {
			vec2 q = (in_ - lo) / max(hi - lo, vec2(0.01));
			vec2 m = (hi - lo) * tile_m[l];
			gl = room_behind(q, m, into, seed, sky_c * li.g * 1.15) + base * 0.10 * sky_c * li.g;
			if (night > 0.0) {
				float r = fract(seed * 43.7);
				vec3 lamp = mix(vec3(0.86, 0.53, 0.24), vec3(0.34, 0.37, 0.39), step(0.93, r)) * (0.30 + 0.5 * fract(r * 17.0));
				gl += step(0.62, r) * night * lamp * (0.25 + room_behind(q, m, into, seed, vec3(1.0)) * 2.6);
			}
		}
		col = mix(col, gl * (1.0 - fr) + across * fr * 1.6, shop ? smoothstep(0.15, 0.32, t.a) : t.a);
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
