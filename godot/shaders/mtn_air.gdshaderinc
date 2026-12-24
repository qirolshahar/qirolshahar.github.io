// The mountain's light and air, the same numbers the film was made with. Sun and shadow are worked out beforehand in
// Blender's scene: nothing here casts a shadow except the cars.
const vec3 SUN_L = vec3(2.1008, 1.5861, 0.8823);      // a white wall facing the sun
uniform vec3 to_sun = vec3(0.46796, 0.0802, -0.8801);

vec3 air_of(vec3 look) {                              // cool and dim, golden towards the sun, a warm breath opposite it
	float x = dot(look, to_sun);
	float a = max(x, 0.0); a = pow(a, 14.0);
	float b = max(-x, 0.0); float b2 = b * b; b = b2 * b2 * b;
	return vec3(0.030, 0.031, 0.038) + vec3(0.60, 0.42, 0.17) * a + vec3(0.085, 0.058, 0.040) * b;
}
vec4 air(vec3 at, vec3 eye, float reach) {            // rgb: what the air adds, a: what it lets through
	vec3 v = at - eye;
	float d = length(v);
	float k = exp(-d / reach);
	return vec4(air_of(v / max(d, 0.001)) * (1.0 - k), k);
}
// a bumpy surface too small to see still catches more of a low sun than a flat one
float lit(float x, float rough) { return 0.5 * (x + sqrt(x * x + rough * rough)); }
// the light renderer takes a shader's colour as a screen colour and squares it up itself, the full one takes light as it is
vec3 seen(vec3 c, bool screen) {
	return screen ? max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0)) : c;
}
