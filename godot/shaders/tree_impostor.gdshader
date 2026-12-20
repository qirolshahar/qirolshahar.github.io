shader_type spatial;
// v71: a far tree drawn as its own picture on two crossed cards (tools/make_lite_trees.gd makes the picture).
// The picture holds the tree's colours under even light; the cards are lit here as if they faced the camera and
// tipped a little toward the sky, so the far trees darken at night and in shade like the near ones.
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float brightness = 1.0;

void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = mix(c.rgb,vec3(dot(c.rgb,vec3(0.26,0.62,0.12))),0.14) * brightness;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.9;
	vec3 sky = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(vec3(0.0, 0.0, 1.0) + sky * 0.6);
}
