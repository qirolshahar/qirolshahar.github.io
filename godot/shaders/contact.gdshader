// Grounded footprint and a soft penumbra under the body. Keep depth testing
// so nearby kerbs, shoes and stairs occlude the patch.
shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float soft = 1.0 - smoothstep(0.0, 1.0, dot(p,p));
	vec2 feet = vec2((abs(p.x) - 0.21) * 3.9, p.y * 2.8);
	float core = 1.0 - smoothstep(0.0, 1.0, dot(feet,feet));
	ALBEDO = vec3(0.012,0.016,0.02);
	ALPHA = 0.23 * soft * soft + 0.20 * core;
}
