shader_type spatial;
// The hero's hair and lashes (v152): tufts cut out by their picture, dark at the roots, a dull sheen along the strand.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;
uniform sampler2D col : source_color, filter_linear_mipmap_anisotropic;
uniform float damp = 0.0;
void fragment() {
	vec4 t = texture(col, UV);
	// keep thin strands solid when they get small on the screen
	vec2 px = UV * vec2(textureSize(col, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	float a = t.a * (1.0 + lod * 0.28);
	a = (a - 0.42) / max(fwidth(a), 0.0001) + 0.5;
	ALPHA = clamp(a, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = t.rgb * mix(0.55, 1.25, COLOR.r);
	ROUGHNESS = 0.58 - 0.2 * damp;
	SPECULAR = 0.18;
	EMISSION = t.rgb * 0.05 * COLOR.r;
}
