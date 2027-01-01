shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// What people have put on their houses and before them: gutters, gas pipes, vines on their trellises, benches, number plates.
// One mesh for every 60 m; each corner carries its light: sun, sky, lamps, and a number of its own.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2DArray twigs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D plates : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 wp;
varying vec4 haze;
varying vec3 li;
varying vec3 nw;
varying flat int code;
varying flat float own;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = normalize(mat3(MODEL_MATRIX) * NORMAL);
	code = int(COLOR.a * 255.0 + 0.5);
	own = one_of(CUSTOM0.r, 3);
	vec3 l = vec3(one_of(CUSTOM0.r, 0), one_of(CUSTOM0.r, 1), one_of(CUSTOM0.r, 2));
	l.gb *= l.gb * 2.0;
	if (code < 100) {
		float w = TIME * 1.7 + at.x * 0.9 + at.z * 0.7 + own * 6.28;
		at.y += 0.018 * sin(w);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
		l.r = day_air(l.r, at, vec3(0.0, 0.3, 0.0), CAMERA_POSITION_WORLD);
		li = sun_c * l.r * (0.55 + 0.45 * own) + (sky_c * 1.25 + sun_c * 0.05) * (0.42 + 0.58 * l.g) + lamp_c * l.b * 0.5;
	} else {
		float up = 0.5 + 0.5 * nw.y;
		l.r = day_air(l.r, at, nw * 0.6, CAMERA_POSITION_WORLD);
		li = sun_c * (l.r * max(dot(nw, to_sun), 0.0) / to_sun.y) + sky_c * BOUNCE * (corner(l.g) * (0.72 + 0.28 * up)) + thrown() + lamp_c * l.b;
	}
	wp = at;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 base = dec(COLOR.rgb);
	float shine = 0.0;
	if (code < 100) {
		vec4 t = texture(twigs, vec3(UV, 8.0 + floor(float(code - 64) / 5.0 + 0.5)), -0.5);
		if (t.a < 0.42) discard;
		base = dec(t.rgb) * COLOR.rgb * mix(vec3(0.95, 1.10, 0.62), vec3(1.25, 1.22, 0.66), own) * 1.35;
		vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
		float through = max(dot(look, to_sun), 0.0);
		// from below the sun shines through the leaves
		float under = smoothstep(0.0, 0.4, look.y);
		base *= 1.0 + 0.55 * through * through - 0.30 * under;
	} else if (code < 200) {
		base = dec(texture(plates, UV).rgb);
		shine = 0.06;
	} else {
		// paint and tin after some years outside
		float g = fract(sin(dot(floor(wp.xz * 9.0) + floor(wp.y * 9.0), vec2(12.9898, 78.233))) * 43758.5453);
		base *= 0.92 + 0.14 * g;
	}
	vec3 col = base * li;
	if (shine > 0.0) {
		vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
		col = mix(col, sky_of(reflect(-look, nw)) * (1.0 - 0.9 * night), shine);
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
