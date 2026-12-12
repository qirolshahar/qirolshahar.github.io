shader_type spatial;
// Grass clumps on the lawn strips: a 2x2 atlas of photographed clumps, picked per instance, swaying a little.
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0, 1.06, 0.84);

varying float lv;

void vertex() {
	lv = UV.y;
	float q = INSTANCE_CUSTOM.r;
	vec2 off = vec2(mod(q, 2.0), floor(q / 2.0)) * 0.5;
	UV = UV * 0.5 + off;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.7 + wp.x * 0.7 + wp.z * 0.5) * 0.06 * VERTEX.y;
	VERTEX.x += sway;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb * tint * (1.0 - 0.2 * lv);
	ROUGHNESS = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
