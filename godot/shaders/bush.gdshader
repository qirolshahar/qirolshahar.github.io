shader_type spatial;
// Clipped shrubs and hedges: lumpy green mounds with a leafy speckle, lighter where the sun catches the tips.
render_mode cull_back;

uniform vec3 leaf_a : source_color = vec3(0.16, 0.36, 0.1);
uniform vec3 leaf_b : source_color = vec3(0.38, 0.58, 0.16);
uniform vec3 flower : source_color = vec3(0.86, 0.3, 0.46);
uniform float flowers = 0.0;
uniform float night = 0.0;

varying vec3 wpos;
varying float hgt;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hgt = VERTEX.y;
}

void fragment() {
	float n = noise(wpos * 3.0) * 0.6 + noise(wpos * 9.0) * 0.4;
	float speck = step(0.62, noise(wpos * 22.0));
	vec3 col = mix(leaf_a, leaf_b, smoothstep(0.25, 0.85, n));
	col = mix(col * 0.55, col, smoothstep(0.0, 0.9, hgt));
	col = mix(col, leaf_b * 1.25, speck * 0.35);
	float fl = step(1.0 - flowers * 0.12, noise(wpos * 14.0 + 3.0)) * step(0.4, hgt);
	col = mix(col, flower, fl);
	col=mix(col,vec3(dot(col,vec3(0.26,0.62,0.12))),0.16);
	ALBEDO = mix(col, col * vec3(0.66, 0.72, 0.9), night);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	// bump the normal with the leaf noise so the mound doesn't read as smooth plastic
	vec3 g = vec3(noise(wpos * 7.0 + vec3(0.1, 0, 0)) - noise(wpos * 7.0 - vec3(0.1, 0, 0)),
		noise(wpos * 7.0 + vec3(0, 0.1, 0)) - noise(wpos * 7.0 - vec3(0, 0.1, 0)),
		noise(wpos * 7.0 + vec3(0, 0, 0.1)) - noise(wpos * 7.0 - vec3(0, 0, 0.1)));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(g * 1.6, 0.0)).xyz);
	BACKLIGHT = vec3(0.18, 0.3, 0.08);
}
