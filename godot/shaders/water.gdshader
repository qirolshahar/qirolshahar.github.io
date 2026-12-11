shader_type spatial;
// The canal: moving ripples, sky reflection at grazing angles, clear green-blue near the banks.
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.07, 0.28, 0.34);
uniform vec3 shallow : source_color = vec3(0.2, 0.48, 0.44);
uniform float night = 0.0;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float waves(vec2 p) {
	return noise(p * 0.35 + vec2(0.0, TIME * 0.5)) * 0.6 + noise(p * 0.9 - vec2(TIME * 0.3, TIME * 0.8)) * 0.4;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.5;
	float h = waves(p);
	vec3 n = normalize(vec3(waves(p + vec2(e, 0)) - h, 0.25, waves(p + vec2(0, e)) - h));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, 0.4 + 0.3 * h) * (1.0 - 0.6 * night);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6 + 0.4 * fres;
}
