shader_type spatial;
render_mode unshaded, shadows_disabled;
// Boulders (COLOR: the light round each corner, and its sun)
#include "res://shaders/hill_air.gdshaderinc"
uniform sampler2D skin : filter_linear_mipmap, repeat_disable;
varying vec4 haze;
varying vec3 day;
void vertex() {
	haze = air((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	day = sun_c / to_sun.y * (max(dot(NORMAL, to_sun), 0.0) * COLOR.a) + around(COLOR.rg);
}
void fragment() {
	vec3 c = texture(skin, UV).rgb;
	c *= c;
	c = mix(c, dot(c, vec3(0.34, 0.52, 0.14)) * vec3(1.20, 1.02, 0.78), 0.7);      // the same stone as the cliffs
	ALBEDO = seen(c * mix(1.0, 0.62, wet) * day * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
