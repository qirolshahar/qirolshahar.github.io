shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// what the house of the lift game does to the ground round it: its shade, the darker foot of its walls, and after dark the glow of its lamps
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_sheets.gdshaderinc"
uniform sampler2D marks : filter_linear_mipmap, repeat_disable;       // the ground with the house: sun, sky, roots of the white and the red light
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 v = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	float l = length(v);
	POSITION = PROJECTION_MATRIX * vec4(v * (1.0 - min(0.16, l * 0.04) / l), 1.0);      // (a little nearer to the eye, so that it lies on the ground)
}
void fragment() {
	vec4 m = texture(marks, UV);
	vec2 e = min(UV, 1.0 - UV);
	float rim = smoothstep(0.0, 0.06, min(e.x, e.y));
	vec3 lit = light_at(wp.xz, wp.xz, wp.y);
	float sun = day_ground(lit.r, wp, CAMERA_POSITION_WORLD);
	vec2 a = lit.gb;
	a *= a * 2.0;
	const vec3 eye = vec3(0.30, 0.59, 0.11);
	float s0 = dot(sun_c, eye) * sun, k0 = dot(sky_c, eye) * corner(a.r) + dot(thrown(), eye), l0 = dot(lamp_c, eye) * a.g;
	float f = (s0 * mix(1.0, m.r, (1.0 - turned) * rim) + (k0 + l0) * mix(1.0, 0.25 + 0.75 * m.g, rim)) / max(s0 + k0 + l0, 1e-4);
	vec3 more = (vec3(1.0, 0.90, 0.76) * m.b * m.b * 0.30 * 0.75 + vec3(1.0, 0.055, 0.03) * m.a * m.a * 0.30 * 4.5) * 0.16 * night * rim;
	vec3 was = vec3(0.016);
	ALBEDO = (seen(was + more, OUTPUT_IS_SRGB) - seen(was, OUTPUT_IS_SRGB)) * air(wp, CAMERA_POSITION_WORLD).a;
	ALPHA = 1.0 - (OUTPUT_IS_SRGB ? pow(f, 0.52) : f);
}
