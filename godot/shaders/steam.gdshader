shader_type spatial;
// Steam from a split radiator: hot coolant flashing to vapour. Soft,
// wispy puffs that are brighter where the sun lights their tops, greyer
// underneath, and that break up from the edges as they mix with the air
// instead of fading as a flat disc. Works for CPUParticles (COLOR carries
// the age) and for single quads (fade). Unshaded and cheap for Intel.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float fade = 1.0;
uniform float density = 0.75;
uniform vec3 lit_color : source_color = vec3(0.96, 0.97, 0.98);
uniform vec3 shade_color : source_color = vec3(0.55, 0.58, 0.61);
varying vec3 seed;
varying float spin;
void vertex(){
	seed = MODEL_MATRIX[3].xyz;
	spin = fract(sin(dot(seed, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	// Face the camera, keep the particle's scale.
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size.x, INV_VIEW_MATRIX[1] * size.y, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
float fbm(vec2 p){
	float a = texture(grain, p).r * 0.55;
	a += texture(grain, p * 2.13 + 0.37).r * 0.30;
	a += texture(grain, p * 4.71 + 0.71).r * 0.15;
	return a;
}
void fragment(){
	vec2 st = UV - 0.5;
	float c = cos(spin * 6.2832), s = sin(spin * 6.2832);
	st = mat2(vec2(c, -s), vec2(s, c)) * st;
	float t = TIME * 0.35 + spin * 9.0;
	vec2 q = st * 0.55 + vec2(spin, spin * 1.7);
	// Domain warp: rolling, curling edges.
	vec2 warp = vec2(fbm(q + vec2(0.0, t * 0.6)), fbm(q + vec2(5.2, -t * 0.5))) - 0.5;
	float n = fbm(q * 1.4 + warp * 0.6 + vec2(t * 0.1, -t * 0.25));
	float r = length(st + warp * 0.18) * 2.0;
	float body = 1.0 - smoothstep(0.25, 1.0, r);
	float age = 1.0 - COLOR.a * fade;          // 0 fresh .. 1 gone
	float erode = 0.06 + age * 0.6;
	float d = smoothstep(erode, erode + 0.38, n * body + body * 0.35);
	// Sun from above: tops of the puff bright, underside in its own shade.
	float lit = clamp(0.55 - st.y * 1.1 + (n - 0.5) * 0.9, 0.0, 1.0);
	ALBEDO = mix(shade_color, lit_color, lit) * COLOR.rgb;
	ALPHA = d * density * COLOR.a * fade;
}
