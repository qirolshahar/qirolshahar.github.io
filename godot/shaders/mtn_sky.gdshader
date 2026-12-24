shader_type sky;
// The film's evening sky, kept as a picture with the brightness squeezed; the sun itself is drawn over it.
uniform sampler2D pic : filter_linear, repeat_enable;
uniform vec3 to_sun = vec3(0.46796, 0.0802, -0.8801);    // the lamp's direction; in the picture the sun stands a little lower
const vec3 DISC = vec3(0.46859, 0.06171, -0.88127);
uniform bool screen = true;               // the light renderer (see seen() in mtn_air)
void sky() {
	vec2 uv = vec2(0.5 + atan(EYEDIR.z, EYEDIR.x) / TAU, 0.5 - asin(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	vec3 e = textureLod(pic, uv, 0.0).rgb;
	vec3 c = (exp2(e * 10.4929) - 1.0) / 60.0;
	if (!AT_CUBEMAP_PASS) {
		float k = dot(EYEDIR, DISC);
		c += vec3(26.0, 17.0, 7.5) * smoothstep(0.99994, 0.99998, k);
	} else {
		c = min(c, vec3(7.0));
	}
	COLOR = screen ? max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0)) : c;
}
