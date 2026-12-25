// Samarkand's light and air. Sun, shade, skylight and lamps are worked out beforehand in Blender: the sun stands still
// in the south-east, 39 degrees up, and only its strength and colour change with the hour.
const vec3 to_sun = vec3(0.6862, 0.6293, 0.3649);
uniform vec3 sun_c = vec3(1.02, 0.84, 0.64);          // what level ground gets from the sun
uniform vec3 sky_c = vec3(0.22, 0.27, 0.35);          // and from the open sky
uniform vec3 lamp_c = vec3(0.0);                      // and from the street lamps
uniform vec3 haze_c = vec3(0.26, 0.31, 0.38);         // the air far away
uniform vec3 haze_s = vec3(0.26, 0.18, 0.10);         // and its glow towards the sun
uniform float haze_far = 2600.0;
uniform float night = 0.0;
uniform float wet = 0.0;

vec4 air(vec3 at, vec3 eye) {                         // rgb: what the air adds, a: what it lets through
	vec3 v = at - eye;
	float d = length(v);
	float k = exp(-d / haze_far);
	float x = max(dot(v / max(d, 0.001), to_sun), 0.0);
	x *= x; x *= x;
	return vec4((haze_c + haze_s * x) * (1.0 - k), k);
}
vec3 dec(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
// the light renderer takes a shader's colour as a screen colour and squares it up itself, the full one takes light as it is
vec3 seen(vec3 c, bool screen) {
	return screen ? max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0)) : c;
}
vec3 sky_of(vec3 d) {                                 // a plain sky for windows, water and wet streets
	float u = max(d.y, 0.0);
	float x = max(dot(d, to_sun), 0.0);
	return mix(haze_c * 1.05, sky_c * vec3(0.42, 0.55, 0.80), smoothstep(0.0, 0.55, u)) + haze_s * pow(x, 24.0) * 1.6;
}
