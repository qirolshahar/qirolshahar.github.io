shader_type spatial;
render_mode unshaded, shadows_disabled;
// Roadside posts (many at once) and arrow boards: plain paint; INSTANCE_CUSTOM or `share`: sun below, sun above, sky below, sky above
#include "res://shaders/mtn_air.gdshaderinc"
uniform vec4 share = vec4(1.0, 1.0, 0.8, 0.8);
uniform bool many = false;
uniform bool square = false;
uniform vec3 sky_light = vec3(0.102, 0.14, 0.227);
varying vec3 paint;
void vertex() {
	vec4 k = many ? INSTANCE_CUSTOM : share;
	float up = clamp(VERTEX.y / 0.86, 0.0, 1.0);
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 c = square ? COLOR.rgb * COLOR.rgb : COLOR.rgb;
	float nl = max(dot(n, to_sun), 0.0) * mix(k.x, k.y, many ? up : 0.7);
	vec4 h = air((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, 5200.0);
	vec3 bounce = vec3(0.085, 0.048, 0.022) * k.x * (0.6 - 0.4 * n.y);
	paint = c * (SUN_L * nl + sky_light * (mix(k.z, k.w, up) * (0.62 + 0.38 * n.y)) + bounce) * h.a + h.rgb;
}
void fragment() { ALBEDO = seen(paint, OUTPUT_IS_SRGB); }
