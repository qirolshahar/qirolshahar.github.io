shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Grass and bushes on crossed cards; leaves let the sun through.
#include "res://shaders/hill_air.gdshaderinc"
uniform sampler2D leaf : filter_linear_mipmap, repeat_disable;
uniform float cut = 0.4;
varying vec4 haze;
varying vec3 day;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(p, CAMERA_POSITION_WORLD);
	float t = max(dot(normalize(p - CAMERA_POSITION_WORLD), to_sun), 0.0);
	day = sun_c * (day_air(COLOR.a, p, vec3(0.0, 0.5, 0.0), CAMERA_POSITION_WORLD) * (0.52 + 0.45 * t * t)) + around(COLOR.rg);
	VERTEX.xz += vec2(sin(TIME * 1.7 + p.x * 0.9 + p.z), cos(TIME * 1.3 + p.z * 1.1)) * 0.018 * (1.0 - UV2.y);
}
void fragment() {
	vec4 c = texture(leaf, UV);
	if (c.a < cut) discard;
	vec3 k = c.rgb * c.rgb * vec3(0.86, 0.80, 0.84);
	ALBEDO = seen(k * day * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
