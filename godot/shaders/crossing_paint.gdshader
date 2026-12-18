shader_type spatial;
render_mode cull_back;

uniform sampler2D aggregate_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
varying vec2 location_m;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	location_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 pos = location_m;
	float footprint = max(length(dFdx(pos)), length(dFdy(pos)));
	float sharp = 1.0 - smoothstep(0.017, 0.075, footprint);
	float marks = grain(floor(pos * 73.0));
	float large = grain(floor(pos * 8.0));
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float flake = step(mix(0.045, 0.17, 1.0 - smoothstep(0.0, 0.09, edge)), marks);
	if (sharp * (1.0 - flake) > 0.59) {
		discard;
	}
	float wear = grain(floor(pos * 24.0));
	float tone = (0.83 + 0.15 * large) * mix(1.0, 0.87 + 0.23 * wear, sharp);
	ALBEDO = vec3(0.86, 0.845, 0.795) * tone * mix(1.0, 0.81, wet);
	NORMAL_MAP = texture(aggregate_normal, pos / 4.5).rgb;
	NORMAL_MAP_DEPTH = mix(0.5, 0.28, wet);
	ROUGHNESS = mix(0.78 + 0.12 * large, 0.40, wet);
}
