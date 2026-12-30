shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://shaders/north_model.gdshaderinc"
void fragment() {
	vec4 t = has_tex ? texture(tex, UV) : vec4(1.0);
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
	// leaves deeper green than the picture, each cluster a little lighter or darker, the crown's inside in shade
	float var_ = 0.72 + 0.34 * hh(floor(wp * 0.9));
	vec3 col = shade(base.rgb * t.rgb * vec3(0.74, 0.86, 0.66) * var_, normalize(n + vec3(0.0, 0.35, 0.0)), eye);
	ALBEDO = seen(mix(col, col * haze.a + haze.rgb, 0.5), OUTPUT_IS_SRGB);
	ALPHA = t.a * base.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
