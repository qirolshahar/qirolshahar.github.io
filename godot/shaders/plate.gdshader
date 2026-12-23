shader_type spatial;
// A number plate or its black holder. They stand a millimetre or two in front of the bumper, less than the depth buffer
// can tell apart from thirty metres, and less than a bumper thinned for the distance moves: white and black stripes
// flickered through the letters. So the plate is drawn a little nearer to the eye than it is: along the line of sight,
// where it covers the same points of the picture.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;      // letters pressed into the metal
uniform float relief_depth = 0.0;
uniform float glow = 0.0;           // retro-reflective: a touch of its own light, so it reads at night and in the shade
uniform float rough = 0.55;
uniform float metal = 0.0;
uniform float lift = 0.012;         // metres nearer to the eye, and how much more for every metre away
uniform float lift_far = 0.0035;

void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = max(length(v), 0.01);
	POSITION = PROJECTION_MATRIX * vec4(v * max(1.0 - (lift + lift_far * d) / d, 0.5), 1.0);
}

void fragment() {
	vec3 c = texture(picture, UV).rgb * tint.rgb;
	ALBEDO = c;
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = relief_depth;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = c * glow;
}
