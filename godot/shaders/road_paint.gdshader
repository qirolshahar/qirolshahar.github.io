shader_type spatial;
// Painted road lines: the paint lies on the grains of the asphalt below it and has come off the lowest ones.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint : source_color = vec3(0.92, 0.92, 0.88);
uniform float wet = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world.xz / 4.5;
	vec3 rock = texture(stone, uv).rgb;
	float luma = dot(rock, vec3(0.3, 0.59, 0.11));
	float old = texture(stone, vec2(uv.x + uv.y, uv.y - uv.x) * 0.19).g;
	float cover = smoothstep(0.012, 0.15, luma + 0.35 * (old - 0.12));
	ALBEDO = mix(rock * vec3(0.60, 0.625, 0.655), paint * (0.72 + 0.9 * luma), 0.32 + 0.62 * cover);
	vec2 bump = texture(relief, uv).rg * 2.0 - 1.0;
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(bump.x, 0.0, -bump.y) * 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO *= 1.0 - 0.22 * wet;
	ROUGHNESS = mix(0.78, 0.31, wet);
	SPECULAR = 0.3;
}
