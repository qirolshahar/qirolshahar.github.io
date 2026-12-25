shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;
// Fountains: thin columns of falling drops, always turned to the eye.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying float far_;
varying float r_;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 to = normalize((CAMERA_POSITION_WORLD - o) * vec3(1.0, 0.0, 1.0));
	vec3 side = vec3(to.z, 0.0, -to.x);
	float beat = 0.9 + 0.1 * sin(TIME * 2.0 + o.x);
	vec3 p = o + side * VERTEX.x * (0.35 + 0.65 * UV.y) + vec3(0.0, VERTEX.y * beat, 0.0);
	far_ = distance(o, CAMERA_POSITION_WORLD);
	r_ = fract(o.x * 3.7 + o.z * 1.9);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	float up = 1.0 - UV.y;
	float x = abs(UV.x - 0.5) * 2.0;
	float n = texture(noise, vec2(UV.x * 0.35 + r_, UV.y * 0.6 - TIME * 0.9)).r;
	float a = smoothstep(1.0, 0.1, x) * smoothstep(0.28, 0.62, n + 0.12) * smoothstep(1.0, 0.86, up);
	ALBEDO = seen((sky_c * 0.62 + sun_c * 0.22 + lamp_c * 0.3) * (0.7 + 0.6 * n), OUTPUT_IS_SRGB);
	ALPHA = a * 0.62 * (1.0 - smoothstep(110.0, 150.0, far_));
}
