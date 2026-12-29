shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://shaders/north_model.gdshaderinc"
void fragment() {
	vec4 t = has_tex ? texture(tex, UV) : vec4(1.0);
	vec3 c = base.rgb * t.rgb;
	// a curtain wall drawn without a picture (the skyline's towers): a dark spandrel each floor, bright mullions
	float wall = glassy * (has_tex ? 0.0 : 1.0) * step(abs(normalize(wn).y), 0.5);
	float fl = fract(wp.y / 3.6);
	float mu = fract((wp.x + wp.z) / 1.6);
	float band = (fl < 0.2 ? 0.45 : 1.0) * (mu < 0.07 ? 1.5 : 1.0);
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 col = shade(c, n, eye) * mix(1.0, band, wall);
	// at night: a pane in three or so of the dark glass is lit from inside, warm; the model's lamps are alight
	float pane = glassy * (has_tex ? 1.0 - smoothstep(0.08, 0.3, dot(t.rgb, vec3(0.3, 0.55, 0.15))) : step(0.2, fl) * step(0.07, mu) * 0.6) * step(abs(n.y), 0.5);
	float on = step(0.62, hh(floor(wp / vec3(3.3, 3.2, 3.3)) + 0.37));
	col += night * (pane * on * vec3(1.0, 0.72, 0.42) * 0.9 + glow * base.rgb * 1.6);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
