shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://shaders/north_model.gdshaderinc"
void fragment() {
	vec4 t = has_tex ? texture(tex, UV) : vec4(1.0);
	vec3 c = base.rgb * t.rgb;
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 col = shade(c, n, eye);
	// at night: a pane in three or so of the dark glass is lit from inside, warm; the model's lamps are alight
	float pane = glassy * (1.0 - smoothstep(0.08, 0.3, dot(t.rgb, vec3(0.3, 0.55, 0.15)))) * step(abs(n.y), 0.5);
	float on = step(0.62, hh(floor(wp / vec3(3.3, 3.2, 3.3)) + 0.37));
	col += night * (pane * on * vec3(1.0, 0.72, 0.42) * 0.9 + glow * base.rgb * 1.6);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
