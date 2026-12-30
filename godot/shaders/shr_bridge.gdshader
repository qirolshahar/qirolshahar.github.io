shader_type spatial;
render_mode unshaded, shadows_disabled;
// The road bridge into Shirin in what it is made of: cast and board-marked concrete, paving, oiled wood, galvanised steel. Sun and sky
// lie on its corners (on what is walked on: in the picture of the deck), rain has run down it, the river has stained its feet.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
#include "res://shaders/shr_bridge.gdshaderinc"
uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray stuffn : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
const float size[16] = float[](3.0, 2.4, 2.2, 2.0, 1.0, 1.6, 1.8, 3.0, 2.0, 4.0, 4.0, 1.0, 1.0, 1.0, 1.0, 1.0);
varying vec3 wp;
varying vec3 wn;
varying vec4 haze;
varying flat float mat;
varying flat float what;
varying flat float own;
varying flat float tint;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	mat = floor(COLOR.r * 255.0 / 16.0);
	what = floor(COLOR.b * 255.0 / 16.0);
	tint = COLOR.g * 2.0;
	own = COLOR.a;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 look = CAMERA_POSITION_WORLD - wp;
	float d = length(look);
	look /= d;
	vec3 n = normalize(wn);
	vec2 br = on_bridge(wp);
	float h = wp.y + 66.0;                                              // over the river
	vec2 li = UV2;
	vec3 cs = vec3(1.0, 1.0, 0.0);
	if (what == 3.0) li = on_deck(br);
	if (d < 140.0 && n.y > 0.5) cs = car_shade(wp);
	float v = texture(noise, vec2(UV.x * 0.031 + own * 3.7, UV.y * 0.047)).r - 0.5;
	float v2 = texture(noise, UV * 0.17 + own * 7.1).g - 0.5;
	vec3 base;
	float metal = 0.0;
	float gloss = 0.0;
	if (mat < 10.5) {
		vec2 q = UV / size[int(mat)] + vec2(own * 5.3, own * 2.9);
		base = dec(texture(stuff, vec3(q, mat)).rgb);
		// the grain of the photograph stands out in slanting light
		if (d < 70.0) {
			vec3 dp1 = dFdx(wp), dp2 = dFdy(wp);
			vec2 du1 = dFdx(UV), du2 = dFdy(UV);
			vec3 t = cross(dp2, n) * du1.x + cross(n, dp1) * du2.x;
			vec3 b = cross(dp2, n) * du1.y + cross(n, dp1) * du2.y;
			float k = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-12));
			vec3 m = texture(stuffn, vec3(q, mat)).rgb * 2.0 - 1.0;
			n = normalize(mix(n, normalize(t * k * m.x + b * k * m.y + n * m.z), clamp(1.4 - d / 50.0, 0.0, 1.0)));
		}
	} else if (mat == 12.0) {
		base = vec3(0.40, 0.41, 0.42) * (1.0 + 0.30 * v2);              // zinc, clouded
		metal = 0.45;
	} else if (mat == 13.0) {
		base = vec3(0.70, 0.70, 0.68);
		gloss = 0.05;
	} else if (mat == 14.0) {
		base = vec3(0.035);
		gloss = 0.05;
	} else {
		base = vec3(0.30, 0.31, 0.32);
		gloss = 0.35;
	}
	base *= tint * (1.0 + 0.34 * v + 0.20 * v2);
	float upright = 1.0 - smoothstep(0.35, 0.8, abs(n.y));
	if (mat < 2.5) {
		// every cast has its own shade
		float at = mat == 1.0 ? UV.y / 2.4 : what == 4.0 ? UV.y / 3.0 : UV.x / 4.0;
		if (what == 1.0 || what == 2.0 || what == 4.0) {
			float w = fwidth(at);
			float cell = floor(at);
			base *= (what == 4.0 ? 0.97 : 0.93) + (what == 4.0 ? 0.06 : 0.14) * fract(sin(cell * 12.9898 + own * 41.0) * 43758.5453);
			float len = mat == 1.0 ? 2.4 : what == 4.0 ? 3.0 : 4.0;
			float j = abs(fract(at + 0.5) - 0.5) * len;
			base *= 1.0 - (what == 4.0 ? 0.20 : 0.50) * (1.0 - smoothstep(0.008, 0.016 + w * len, j)) * clamp(1.2 - w * 3.0, 0.0, 1.0);
			if (mat == 0.0 && upright > 0.5) base *= 1.0 - 0.28 * (1.0 - smoothstep(0.0, 0.45, j)) * smoothstep(0.42, 0.62, texture(noise, vec2(cell * 0.37 + own, UV.y * 0.05)).r + 0.1);
		}
		// rain draws the dust down
		if (upright > 0.0) {
			float along = what == 4.0 || mat == 1.0 ? UV.x : UV.x;
			float s = texture(noise, vec2(along * 0.23, wp.y * 0.011 + own)).r * 0.6 + texture(noise, vec2(along * 0.71, wp.y * 0.021)).g * 0.4;
			base *= mix(vec3(1.0), vec3(0.62, 0.61, 0.585), smoothstep(0.50, 0.72, s) * upright * (what == 4.0 ? 0.42 : 0.85));
			base *= mix(vec3(1.0), vec3(1.07, 1.05, 1.02), smoothstep(0.50, 0.34, s) * upright);
		}
		// its feet: a dark wet edge, green above it, pale lime over that
		float edge = h - 0.16 * v2 - 0.10 * v;
		float in_river = step(14.0, br.y) * step(br.y, 266.0);
		base = mix(base, base * vec3(1.16, 1.15, 1.10), in_river * (1.0 - smoothstep(0.7, 1.3, edge)) * 0.8);
		base = mix(base, vec3(0.085, 0.095, 0.055), in_river * (1.0 - smoothstep(0.28, 0.66, edge)) * 0.85);
		// a skirt of dust and splashes where a wall stands on the land
		base = mix(base, vec3(0.27, 0.225, 0.165), (1.0 - in_river) * upright * (1.0 - smoothstep(0.2, 0.9, edge - (br.y > 266.0 ? 2.4 : 0.0))) * 0.5);
	} else if (mat == 3.0) {
		base *= 1.0 - 0.20 * smoothstep(0.1, 0.35, v2 + v * 0.6);
	} else if (mat == 4.0) {
		base = mix(base, vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(1.05, 1.0, 0.93), 0.18 + 0.25 * smoothstep(0.0, 0.3, v));      // greying where the oil has gone
		gloss = 0.03;
	}
	float nl = max(dot(n, to_sun), 0.0) / to_sun.y;
	float sun = li.r * nl * cs.x;
	float sky = li.g * cs.y * (0.86 + 0.14 * n.y);
	float up = h - (what == 3.0 || abs(br.x) < 15.0 ? 0.0 : 0.0);
	vec3 col = base * mix(1.0, 0.68, wet * step(0.4, n.y)) * (sun_c * sun + sky_c * sky * 1.08 + sun_c * 0.055 * li.g * clamp(0.6 - n.y, 0.0, 1.0));
	col += base * vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps);
	if (metal > 0.0 || gloss > 0.0 || wet > 0.0) {
		vec3 r = reflect(-look, n);
		float f = pow(1.0 - max(dot(look, n), 0.0), 5.0);
		vec3 s = r.y > 0.0 ? sky_of(r) : mix(sky_of(vec3(r.x, 0.02, r.z)), base * sky_c, 0.6);
		col = mix(col, s * li.g * (metal > 0.0 ? vec3(0.62, 0.63, 0.65) : vec3(1.0)), clamp(metal + (gloss + 0.10 * wet * step(0.5, n.y)) * (0.35 + 2.0 * f) + 0.04 * f, 0.0, 0.9));
		col += sun_c * li.r * (metal * 0.8 + gloss * 2.0) * pow(max(dot(r, to_sun), 0.0), 40.0);
	}
	if (night > 0.0) {
		float deck = min(12.0, 8.7 + 0.0150 * clamp(br.y + 80.0, 0.0, 230.0)) - 0.032 * max(-80.0 - br.y, 0.0) - 0.0097 * max(br.y - 226.0, 0.0) - 0.036 * max(br.y - 310.0, 0.0);      // the roadway's height, near enough for the lamps
		col += base * lamp_c * bridge_lamps(br, h - deck, vec3(dot(wn.xz, vec2(0.96849, 0.24904)), dot(wn.xz, vec2(0.24904, -0.96849)), wn.y)) * 1.15;
		if (what == 4.0) {                                              // floodlights at the foot of the pylons
			float k = max(h - deck, 0.0);
			col += base * night * vec3(1.0, 0.80, 0.55) * (0.62 * exp(-k / 26.0) + 0.10) * step(-3.0, h - deck) * (0.75 + 0.25 * abs(n.x));
		}
		if (mat == 15.0) col = mix(col, what == 5.0 ? vec3(1.0, 0.05, 0.03) * (0.5 + 0.5 * sin(TIME * 2.4)) : vec3(1.0, 0.90, 0.72), night);
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
