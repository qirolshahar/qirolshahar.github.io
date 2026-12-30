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
	float band = (fl < 0.2 ? 0.5 : 0.88) * (mu < 0.07 ? 1.25 : 1.0);
	// the ground's own unevenness (grass worn and lush, asphalt patched, paving weathered), in two sizes
	float flatg = smoothstep(0.75, 0.95, normalize(wn).y) * step(wp.y, ground_y + 1.5);
	vec2 gq = wp.xz;
	float g1 = hh(vec3(floor(gq / 17.0), 1.0)); float g2 = hh(vec3(floor(gq / 17.0) + vec2(1.0, 0.0), 1.0));
	float g3 = hh(vec3(floor(gq / 17.0) + vec2(0.0, 1.0), 1.0)); float g4 = hh(vec3(floor(gq / 17.0) + vec2(1.0, 1.0), 1.0));
	vec2 gf = smoothstep(0.0, 1.0, fract(gq / 17.0));
	float gn = mix(mix(g1, g2, gf.x), mix(g3, g4, gf.x), gf.y);
	float gs = hh(vec3(floor(gq / 2.3), 2.0));
	c *= mix(1.0, 0.8 + 0.32 * gn + 0.08 * gs, flatg);
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 col = shade(c, n, eye) * mix(1.0, band, wall);
	// at night: a pane in three or so of the dark glass is lit from inside, warm; the model's lamps are alight
	float pane = glassy * (has_tex ? 1.0 - smoothstep(0.08, 0.3, dot(t.rgb, vec3(0.3, 0.55, 0.15))) : step(0.2, fl) * step(0.07, mu) * 0.6) * step(abs(n.y), 0.5);
	float on = step(0.62, hh(floor(wp / vec3(3.3, 3.2, 3.3)) + 0.37));
	col += night * (pane * on * vec3(1.0, 0.72, 0.42) * 0.9 + glow * base.rgb * 1.6);
	// Shirin seen clear through the air, as in its renders: half the city's haze
	ALBEDO = seen(mix(col, col * haze.a + haze.rgb, glassy > 0.5 ? 0.3 : 0.5), OUTPUT_IS_SRGB);
}
