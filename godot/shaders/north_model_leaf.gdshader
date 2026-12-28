shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://shaders/north_model.gdshaderinc"
void fragment() {
	vec4 t = has_tex ? texture(tex, UV) : vec4(1.0);
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 col = shade(base.rgb * t.rgb, normalize(n + vec3(0.0, 0.6, 0.0)), eye);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
	ALPHA = t.a * base.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
