shader_type spatial;
render_mode unshaded, shadows_disabled;
// Scanned cliffs: the scan's colour and relief, the sun as this very rock sees it (UV2: the way to the sun in the rock's
// own axes, folded into two numbers), and the light round it (COLOR.rg) and the sun's shadow (COLOR.a) for every corner.
#include "res://shaders/hill_air.gdshaderinc"
uniform sampler2D skin : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;
varying vec4 haze;
varying vec3 sun_in;
void vertex() {
	haze = air((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	vec2 o = UV2 * 2.0 - 1.0;
	vec3 s = vec3(o, 1.0 - abs(o.x) - abs(o.y));
	if (s.z < 0.0) s.xy = (1.0 - abs(s.yx)) * vec2(s.x >= 0.0 ? 1.0 : -1.0, s.y >= 0.0 ? 1.0 : -1.0);
	sun_in = normalize(s);
}
void fragment() {
	vec4 c = texture(skin, UV);
	vec3 n = normalize(texture(relief, UV).rgb * 2.0 - 1.0);
	float nl = max(dot(n, sun_in), 0.0);
	vec3 base = c.rgb * c.rgb * mix(1.0, 0.62, wet);
	vec3 col = base * (sun_c / to_sun.y * (nl * smoothstep(0.25, 0.75, COLOR.a) * (0.92 + 0.28 * c.a)) + around(COLOR.rg) * (0.80 + 0.42 * c.a));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
