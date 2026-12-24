shader_type spatial;
render_mode unshaded, shadows_disabled;
// Boulders (COLOR: sky light and sun as baked at each corner)
#include "res://shaders/mtn_air.gdshaderinc"
uniform sampler2D skin : filter_linear_mipmap, repeat_disable;
varying vec4 haze;
varying float nl;
void vertex() {
	haze = air((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, 5200.0);
	nl = lit(dot(NORMAL, to_sun), 0.12) * COLOR.a;
}
void fragment() {
	vec3 c = pow(texture(skin, UV).rgb, vec3(2.0));
	ALBEDO = seen(c * (SUN_L * nl + COLOR.rgb * COLOR.rgb) * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
