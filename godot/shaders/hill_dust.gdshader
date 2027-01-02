shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix, cull_disabled;
// Dust hanging in the air: soft puffs turned to the camera, bright on the side the sun is on.
// INSTANCE_CUSTOM: turn, sun, which picture, age
#include "res://shaders/hill_air.gdshaderinc"
uniform sampler2D puff : filter_linear_mipmap, repeat_disable;
varying vec3 day;
varying vec2 side;
varying float fade;
void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float t = INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.w * 0.7;
	vec2 q = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * VERTEX.xy * size;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rt = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz;
	vec3 p = c + rt * q.x + up * q.y;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
	int k = int(INSTANCE_CUSTOM.z + 0.5);
	UV = UV * 0.5 + vec2(float(k % 2), float(k / 2)) * 0.5;
	vec3 look = normalize(c - eye);
	float f = max(dot(look, to_sun), 0.0);
	float phase = 0.34 + 1.5 * pow(f, 6.0);                 // looking into the sun it glows
	// COLOR.r: dust of the earth (1) or smoke of the tyres (0)
	day = mix(vec3(0.62, 0.63, 0.66), vec3(0.50, 0.37, 0.25), COLOR.r) * (sun_c * (1.1 * INSTANCE_CUSTOM.y * phase) + sky_c * 0.8);
	side = vec2(dot(to_sun, rt), dot(to_sun, up)) * INSTANCE_CUSTOM.y;
	side = mat2(vec2(cos(t), -sin(t)), vec2(sin(t), cos(t))) * side;
	fade = smoothstep(1.2, 4.0, length(c - eye) - size * 0.25);
}
void fragment() {
	vec4 c = texture(puff, UV);
	float a = c.a * COLOR.a * fade;
	float s = dot(c.rg * 2.0 - 1.0, side);
	ALBEDO = seen(day * (0.72 + 0.55 * s + 0.25 * c.b), OUTPUT_IS_SRGB);
	ALPHA = a;
}
