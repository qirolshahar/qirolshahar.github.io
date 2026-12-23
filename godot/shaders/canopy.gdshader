// The normals of leaf cards alone make the whole tree read as flat paper.
// Shape the diffuse response around each crown, with shaded interior leaves.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D leaf_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 centre;
uniform vec3 extent;
uniform float night = 0.0;
varying vec3 leaf_light;
varying vec3 crown_normal;

void vertex() {
	vec3 local = (VERTEX - centre) / max(extent, vec3(0.1));
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = dot(world.xz, vec2(0.49,0.27));
	float breeze = sin(phase + TIME * 1.42) + 0.35 * sin(phase * 3.2 + TIME * 2.33);
	VERTEX.xz += vec2(0.037,0.016) * breeze * smoothstep(0.6, 8.0, VERTEX.y);
	float ripple=sin(phase*4.71+TIME*3.47+world.y*2.15);
	VERTEX.y+=ripple*0.013*smoothstep(0.39,1.06,length(local));
	float shell = smoothstep(0.1, 1.02, length(local));
	float sunward = smoothstep(-0.9,0.85,local.y);
	float variation = sin(phase * 3.73 + world.y * 2.94);
	vec3 tint = mix(vec3(0.39,0.49,0.38),vec3(0.84,0.83,0.60),0.5 + 0.5 * variation);
	leaf_light = tint * (0.42 + 0.36 * shell + 0.30 * sunward) * mix(1.0,0.72,night);
	vec3 outward = local + vec3(0.0,0.32,0.0) + NORMAL * 0.21;
	crown_normal = (MODELVIEW_MATRIX * vec4(outward,0.0)).xyz;
}
void fragment() {
	vec4 leaf = texture(leaf_map, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	vec3 card=NORMAL*(FRONT_FACING?1.0:-1.0);
	vec3 crown=normalize(crown_normal);
	NORMAL=normalize(crown+0.29*card);
	float luma = dot(leaf.rgb, vec3(0.26,0.62,0.12));
	float edge=1.0-smoothstep(0.41,0.97,leaf.a);
	float veins=smoothstep(0.07,0.56,luma);
	ALBEDO=mix(leaf.rgb,vec3(luma)*vec3(1.08,1.02,0.80),0.46)*leaf_light*mix(0.74,1.16,veins);
	ALBEDO+=vec3(0.014,0.017,0.005)*edge*(1.0-night);
	BACKLIGHT = vec3(0.10,0.13,0.036)*(0.51+0.65*veins) * (1.0 - 0.8 * night);
	ROUGHNESS = mix(0.91,0.69,veins);
}
