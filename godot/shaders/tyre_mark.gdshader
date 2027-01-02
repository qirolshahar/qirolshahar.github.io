shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix, cull_disabled;
// rubber on the asphalt: darkest under the edges of the tread, gone where the instance says so
varying float strong;
void vertex() {
	strong = COLOR.a;
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// a little nearer to the eye than the road it lies on
	POSITION = PROJECTION_MATRIX * vec4(v * (1.0 - clamp(0.02 / max(length(v), 1.0) + 0.0012, 0.0, 0.02)), 1.0);
}
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float tread = smoothstep(1.0, 0.72, x) * (0.72 + 0.28 * smoothstep(0.35, 0.75, x));
	ALBEDO = vec3(0.012);
	ALPHA = strong * tread;
}
