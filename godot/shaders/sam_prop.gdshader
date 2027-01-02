shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lamps, signals, signs, fences, benches: painted things under the city's worked-out light. A point above the ground is
// in the sun when the place its sunbeam would reach is.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D sun_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D signs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D goods : filter_linear_mipmap_anisotropic, repeat_disable;       // what lies on the stalls of the bazaar
uniform sampler2D stop_art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // the map, the timetable and the name on a bus shelter
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
uniform float clock = 0.0;                            // the signals' own time, the same as the cars go by
varying vec3 wp;
varying vec4 haze;
varying vec3 li;
varying vec3 nw;
varying flat float code;
varying flat vec4 own;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = normalize(mat3(MODEL_MATRIX) * NORMAL);
	code = COLOR.a * 255.0;
	own = INSTANCE_CUSTOM;                             // ground height, group (-1: none), time offset (things: 1 = on a roof), own number
	float h = clamp(wp.y - own.x, 0.0, 12.0);
	vec2 m = (wp.xz - sun_was.xz / sun_was.y * h - area.xy) / area.zw;
	float sun = textureLod(sun_map, m, 1.0).r;
	sun = day_air(sun, wp, nw * 0.4 + vec3(0.0, 0.2, 0.0), CAMERA_POSITION_WORLD);
	vec2 a = textureLod(amb_map, (wp.xz - area.xy) / area.zw, 1.0).rg;
	a *= a * 2.0;
	if (own.z > 0.5) {                                 // on a roof: the open sky, and nothing in the sun's way
		sun = 1.0;
		a = vec2(0.9, 0.0);
		h = 0.0;
	}
	float up = 0.5 + 0.5 * nw.y;
	li = sun_c * (sun * max(dot(nw, to_sun), 0.0) / to_sun.y) + sky_c * (corner(a.r) * (0.35 + 0.65 * up)) + thrown() + lamp_c * (a.g * mix(0.5, 1.0, up) * smoothstep(9.0, 4.0, h));
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	int c = int(code + 0.5);
	vec3 base = dec(COLOR.rgb);
	vec3 glow = vec3(0.0);
	float shine = 0.0;
	if (c == 16) {
		vec4 t = texture(signs, vec2(UV.x, 1.0 - UV.y));
		if (t.a < 0.5) discard;
		base = FRONT_FACING ? dec(t.rgb) : vec3(0.20, 0.205, 0.21);        // the back of a sign is bare tin
	} else if (c == 17) {
		base = dec(texture(goods, vec2(UV.x, 1.0 - UV.y)).rgb) * 1.08;
	} else if (c == 18) {                                // behind glass, and lit at night
		base = texture(stop_art, UV).rgb;
		glow = base * night * 1.15;
		shine = UV.y > 0.77 ? 0.0 : 0.04;                // (the board over the front is painted tin)
	} else if (c == 240) {
		base *= 0.95;
	} else if (c == 230) {
		shine = 0.25;
	} else if (c == 128) {
		glow = base * vec3(1.0, 0.82, 0.58) * night * 2.6;
		shine = 0.10;
	} else if (c == 96 || c == 64 || c == 32) {
		// the lamps of the signals: green 13 s, amber 3 s, all red 2 s, then the other street's turn
		float on = 0.0;
		if (own.y > -0.5) {
			float t = mod(clock + own.z + (own.y > 0.5 ? 18.0 : 0.0), 36.0);
			on = c == 32 ? step(t, 13.0) : c == 64 ? step(13.0, t) * step(t, 16.0) : step(16.0, t);
		} else {
			on = c == 64 ? step(0.5, fract(clock * 0.8)) : 0.0;
		}
		glow = base * on * 3.4;
		base *= 0.12;
	}
	vec3 col = base * li + glow;
	if (shine > 0.0) {
		vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
		float fr = shine + (1.0 - shine) * pow(1.0 - max(dot(look, nw), 0.0), 5.0);
		col = mix(col, sky_of(reflect(-look, nw)) * (1.0 - 0.9 * night), fr * 0.6);
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
