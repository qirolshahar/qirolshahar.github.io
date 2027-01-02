// Dry steppe round the foot of the mountain north of the town: the plain's fields go over into it, and the foothills'
// skirt wears the same, so that no seam shows between them.
#ifndef NOISE_HERE
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
#endif
uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable;
const vec2 HILL = vec2(-1429.75, -7424.7);
float hill_seg(vec2 p, vec2 a, vec2 b, float r) {
	vec2 d = b - a;
	return distance(p, a + d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - r;
}
// 1 on the mountain's own dry ground .. 0 where the fields begin
float by_hill(vec2 w) {
	vec2 p = w - HILL;
	float d = min(hill_seg(p, vec2(-150.0, 180.0), vec2(20.0, 560.0), 200.0), hill_seg(p, vec2(70.0, 640.0), vec2(70.0, 1120.0), 190.0));
	if (d > 640.0) return 0.0;
	float n = textureLod(noise, w / 530.0, 0.0).r + textureLod(noise, w / 133.0, 0.0).g * 0.4;
	return 1.0 - smoothstep(330.0, 560.0, d + (n - 0.7) * 260.0);
}
vec3 steppe(vec3 p) {                                   // linear
	float a = texture(noise, p.xz / 163.0).r;
	float b = texture(noise, p.zx / 41.0 + 0.3).g;
	float e = texture(noise, p.xz / 9.0).r;
	float f = texture(noise, p.zx / 2.3).g;
	vec3 earth = dec(texture(stuff, vec3(p.xz / 2.6, 8.0)).rgb) * vec3(0.92, 0.84, 0.70);
	vec3 straw = vec3(0.222, 0.182, 0.096);
	vec3 herb = vec3(0.110, 0.118, 0.050);
	float k = smoothstep(0.36, 0.60, a * 0.45 + b * 0.30 + e * 0.25);
	vec3 c = mix(earth, straw * (0.62 + 0.76 * f), 0.35 + 0.6 * k);
	c = mix(c, herb * (0.6 + 0.8 * f), smoothstep(0.44, 0.62, b * 0.5 + e * 0.3 + f * 0.2) * 0.65);
	return c * (0.80 + 0.40 * a);
}
