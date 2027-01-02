shader_type spatial;
render_mode unshaded, shadows_disabled;
// Roadside posts (many at once) and arrow boards: plain paint; INSTANCE_CUSTOM or `share`: sun below, sun above, sky below, sky above
#include "res://shaders/hill_air.gdshaderinc"
uniform vec4 share = vec4(1.0, 1.0, 0.8, 0.8);
uniform bool many = false;
uniform bool square = false;
uniform float head_lamps = 0.0;
varying vec3 paint;
varying vec4 haze;
void vertex() {
	vec4 k = many ? INSTANCE_CUSTOM : share;
	float up = clamp(VERTEX.y / 0.86, 0.0, 1.0);
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 c = square ? COLOR.rgb * COLOR.rgb : COLOR.rgb;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float nl = max(dot(n, to_sun), 0.0) * day_air(mix(k.x, k.y, many ? up : 0.7), p, n, CAMERA_POSITION_WORLD) / to_sun.y;
	haze = air(p, CAMERA_POSITION_WORLD);
	vec3 thrown = sun_c * vec3(0.15, 0.10, 0.06) * k.x * (0.6 - 0.4 * n.y);
	// at night the driver's own lamps find them
	vec3 to = CAMERA_POSITION_WORLD - p;
	float back = head_lamps * max(dot(n, normalize(to)), 0.0) * 0.9 * exp(-length(to) / 30.0);
	paint = c * (sun_c * nl + sky_c * (mix(k.z, k.w, up) * (0.62 + 0.38 * n.y)) + thrown + vec3(1.0, 0.93, 0.80) * back);
}
void fragment() { ALBEDO = seen(paint * haze.a + haze.rgb, OUTPUT_IS_SRGB); }
