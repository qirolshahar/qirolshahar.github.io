shader_type spatial;
render_mode unshaded, shadows_disabled;
// The house of the lift game beside the crash test centre (models/bebip, made by tools/bebip_house.py). What a face is made of
// stands in COLOR.r; its light was worked out in Blender: sun, sky and white lamps in one sheet, the red of the name in another.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D red_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D brick : filter_linear_mipmap_anisotropic, repeat_enable;            // rgb its colour, a how deep a joint lies
uniform sampler2D brick_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granite : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D granite_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D poster : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D ring : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;              // 0 the house, 1 a door leaf, 2 the cabin in the shaft, 3 the riders in it
uniform sampler2D riders : filter_linear_mipmap, repeat_disable;
varying vec3 wp;
varying vec3 at;                   // in the house's own metres, whatever moves
varying vec4 haze;
varying flat int what;
varying vec3 nw;
varying vec3 tw;
uniform mat4 to_house;
varying vec3 sun_h;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = kind == 0 ? VERTEX : (to_house * vec4(wp, 1.0)).xyz;
	what = int(COLOR.r * 25.5 + 0.5);
	nw = mat3(MODEL_MATRIX) * NORMAL;
	// along the wall, the way its picture runs
	vec3 t = abs(NORMAL.y) > 0.7 ? vec3(1.0, 0.0, 0.0) : abs(NORMAL.z) >= abs(NORMAL.x) ? vec3(sign(NORMAL.z), 0.0, 0.0) : vec3(0.0, 0.0, -sign(NORMAL.x));
	tw = mat3(MODEL_MATRIX) * t;
	sun_h = mat3(to_house) * to_sun;
	haze = air(wp, CAMERA_POSITION_WORLD);
}

vec3 street(vec3 rd, float soft) {         // what steel and glass throw back: the sky, and the trees and houses across the street
	float az = atan(rd.x, -rd.z) / 6.2831853;
	float el = asin(clamp(rd.y, -1.0, 1.0)) * 57.29578;
	vec3 c = dec(textureLod(ring, vec2(az, clamp((48.0 - el) / 62.0, 0.01, 0.99)), soft).rgb) * (sky_c / vec3(0.31, 0.37, 0.47)) * 1.25;
	c = mix(c, sky_of(rd), smoothstep(20.0, 34.0, el));
	vec3 floor_ = (sun_c * 0.5 + sky_c) * 0.17;
	return mix(c, floor_, smoothstep(-1.0, -9.0, el));
}

void fragment() {
	vec3 n = normalize(nw);
	vec3 look = CAMERA_POSITION_WORLD - wp;
	float d = length(look);
	look /= d;
	float near = clamp(1.25 - d / 45.0, 0.0, 1.0);
	float sun, open, lamp, red = 0.0;
	float face = max(dot(n, to_sun), 0.0);
	if (kind == 0) {
		vec3 lm = texture(light_map, UV2).rgb;
		red = texture(red_map, UV2).r;
		sun = turned > 0.0 ? mix(lm.r, face * sun_in_air(wp, n, CAMERA_POSITION_WORLD), turned) : lm.r;
		open = lm.g;
		lamp = lm.b * lm.b * 16.0;
		red *= red * 6.0;
	} else if (kind == 1) {
		// the leaves stand half a metre back in their steel reveal: the sun reaches them through its mouth alone
		vec3 s = sun_h / max(sun_h.z, 0.02);
		vec2 m = vec2(at.x + 3.6, at.y) + s.xy * (0.57 - at.z);
		sun = sun_h.z > 0.02 ? face * smoothstep(-0.02, 0.02, 1.05 - abs(m.x)) * smoothstep(-0.02, 0.02, 2.45 - m.y) : 0.0;
		open = 0.42 + 0.10 * smoothstep(2.4, 0.3, at.y) - 0.18 * smoothstep(0.75, 1.05, abs(at.x + 3.6));
		lamp = 0.10;
		red = 0.05;
	} else {
		sun = face * 0.55;
		open = 0.50;
		lamp = 1.15;
	}
	vec3 day = sun_c * sun + sky_c * BOUNCE * corner(open) * (kind == 0 ? min(0.25 + open, 1.0) : 1.0) + thrown();
	float burn = mix(0.42, 1.0, night);
	vec3 bulbs = vec3(1.0, 0.90, 0.76) * lamp * mix(0.14, 0.75, night) + vec3(1.0, 0.055, 0.03) * red * mix(0.15, 4.5, night) + lamp_c * 0.5 * open;
	vec3 lit = day + bulbs;
	vec3 c = vec3(0.1);
	vec3 glow = vec3(0.0);
	float v = texture(noise, at.xz * 0.031 + at.yy * vec2(0.043, 0.027)).r;
	float v2 = texture(noise, (at.xy + at.zz * vec2(0.7, 0.3)) * 0.23).r;
	vec3 up = vec3(0.0, 1.0, 0.0);
	float fres = pow(1.0 - max(dot(n, look), 0.0), 5.0);
	if (kind == 3) {
		vec4 t = texture(riders, UV);
		if (t.a < 0.5) discard;
		c = dec(t.rgb) * 1.5 * lit;
	} else if (what == 0 || what == 3) {
		bool b = what == 0;
		vec2 q = UV / (b ? 1.9 : 1.5);
		vec4 t = b ? texture(brick, q) : texture(granite, q);
		vec3 m = (b ? texture(brick_n, q) : texture(granite_n, q)).rgb * 2.0 - 1.0;
		vec3 nn = normalize(n + (tw * m.x + (abs(n.y) > 0.7 ? vec3(0.0) : up) * m.y) * 0.9 * near);
		c = dec(t.rgb);
		c = b ? c * vec3(0.80, 0.74, 0.74) * (0.80 + 0.40 * v) : mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.5) * vec3(0.36, 0.37, 0.39) * (0.85 + 0.3 * v);
		// rain and dust: pale at the foot, darker streaks under the sills
		if (b) c = mix(c, vec3(0.17, 0.145, 0.115), (1.0 - smoothstep(0.45, 1.25, at.y)) * 0.28 * (0.4 + v2));
		float relief = face > 0.02 ? clamp(max(dot(nn, to_sun), 0.0) / max(face, 0.25), 0.45, 1.5) : 1.0;
		lit = day + sun_c * sun * (relief - 1.0) + bulbs;
		c *= lit * mix(1.0, 0.45 + 0.55 * t.a, near);
		if (!b) c += street(reflect(-look, nn), 3.0) * (0.03 + 0.35 * fres) * open;
	} else if (what == 1) {
		c = vec3(0.060, 0.066, 0.073) * (0.88 + 0.26 * v);
		c = mix(c, vec3(0.13, 0.115, 0.095), 0.16 * smoothstep(0.45, 0.8, v2));
		c *= lit;
		c += street(reflect(-look, normalize(n + tw * (v2 - 0.5) * 0.05)), 4.0) * (0.05 + 0.40 * fres) * open;
		vec3 h = normalize(look + to_sun);
		c += sun_c * sun * pow(max(dot(n, h), 0.0), 60.0) * 0.35;
	} else if (what == 2) {
		// brushed steel: fine lines along it smear what it mirrors up and down
		float line = texture(noise, vec2(UV.x * 0.9, UV.y * 0.012) * 9.0).r * 0.6 + texture(noise, vec2(UV.x * 3.1, UV.y * 0.02) * 9.0).g * 0.4;
		vec3 r = reflect(-look, normalize(n + tw * (line - 0.5) * 0.10 * near));
		vec3 m = street(normalize(r * vec3(1.0, 0.55, 1.0)), 4.5);
		float smear = smoothstep(0.62, 0.80, v2) * 0.22;
		c = m * (0.50 + 0.20 * line) * min(0.18 + open, 1.0) + vec3(0.095, 0.098, 0.104) * (0.80 + 0.4 * line) * lit * (kind == 0 ? 1.0 : 0.8);
		c *= 1.0 - smear * 0.5;
		vec3 h = normalize(look + to_sun);
		float a = dot(h, n), b = dot(h, tw);
		c += sun_c * sun * exp(-b * b * 60.0) * pow(max(a, 0.0), 9.0) * 0.20;
	} else if (what == 5) {
		// poured concrete: the joints of its boards, darker where water ran
		vec2 f = abs(fract(UV / vec2(1.6, 1.2)) - 0.5) * vec2(1.6, 1.2);
		vec2 e = smoothstep(vec2(0.003), vec2(0.010), vec2(0.8, 0.6) - f);
		c = vec3(0.30, 0.292, 0.275) * (0.78 + 0.40 * v) * (0.92 + 0.16 * v2) * mix(1.0, mix(0.62, 1.0, min(e.x, e.y)), near);
		c *= lit;
	} else if (what == 4) {
		// the ribbon of windows: a dim hall behind, the street in the pane
		float pane = floor(UV.x / 1.3);
		float s = fract(pane * 0.37 + 0.21);
		vec3 r = reflect(-look, normalize(n + tw * (s - 0.5) * 0.035 + up * (v2 - 0.5) * 0.02));
		vec3 dir = -look;
		vec2 to = vec2(UV.x, 1.0 - UV.y) + vec2(dot(dir, tw), dir.y) / max(-dot(dir, n), 0.15) * 2.6;
		float tube = smoothstep(0.10, 0.02, abs(fract(to.x / 2.6) - 0.5) * 2.6 - 0.55) * smoothstep(0.05, 0.02, abs(to.y - 1.9) - 0.02);
		vec3 in_ = vec3(0.022, 0.030, 0.030) * (0.4 + night) + vec3(0.9, 0.16, 0.10) * 0.05 * burn * smoothstep(1.6, -1.0, to.y) + vec3(0.80, 0.95, 0.90) * tube * 0.55 * burn;
		float k = 0.06 + 0.60 * fres + 0.05;
		c = in_ + street(r, 1.5) * k * (0.35 + 0.65 * open) + vec3(0.02) * lit;
	} else if (what == 11) {
		// a milk-glass ceiling with its tubes behind
		float tube = smoothstep(0.17, 0.05, abs(fract(UV.x / 0.56) - 0.5) * 0.56);
		glow = vec3(0.93, 0.97, 0.92) * (0.22 + 0.85 * tube) * mix(0.9, 1.25, night);
	} else if (what == 7) {
		glow = vec3(1.0, 0.88, 0.70) * mix(1.15, 1.9, night);
	} else if (what == 8) {
		// letters of milk glass with the light behind: even, a little paler in the middle
		c = vec3(0.50, 0.028, 0.018) * lit * 0.55;
		glow = mix(vec3(1.0, 0.040, 0.020), vec3(1.0, 0.075, 0.045), v2 * 0.5) * mix(0.55, 0.95, night);
	} else if (what == 15) {
		c = vec3(0.60, 0.57, 0.50) * lit * 0.8;
		glow = vec3(1.0, 0.90, 0.74) * mix(0.25, 1.35, night);
	} else if (what == 14) {
		glow = vec3(1.0, 0.045, 0.022) * mix(0.75, 1.15, night);
	} else if (what == 9) {
		vec3 t = dec(texture(poster, UV).rgb);
		c = t * lit * 0.55 + street(reflect(-look, n), 2.0) * (0.035 + 0.45 * fres);
		glow = t * mix(0.62, 1.05, night);
	} else if (what == 12) {
		// chequered rubber before and in the lift
		vec2 f = fract(UV * 9.0) - 0.5;
		c = vec3(0.032, 0.033, 0.035) * (1.0 + 0.7 * smoothstep(0.34, 0.28, length(f)) * near) * (0.8 + 0.5 * v2);
		c = mix(c, vec3(0.12, 0.10, 0.08), 0.18 * smoothstep(0.4, 0.7, v));
		c *= lit;
	} else if (what == 10) {
		c = vec3(0.10, 0.10, 0.10) * (0.7 + 0.6 * v) * lit;
	} else {
		c = vec3(0.018, 0.019, 0.021) * (0.85 + 0.3 * v) * lit;
		c += street(reflect(-look, n), 3.5) * (0.035 + 0.40 * fres) * min(open + 0.1, 1.0);
	}
	if (wet > 0.01 && what != 9 && open > 0.35 && glow == vec3(0.0) && kind == 0) c *= 1.0 - 0.28 * wet * smoothstep(0.35, 0.8, open);
	ALBEDO = seen((c + glow) * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
