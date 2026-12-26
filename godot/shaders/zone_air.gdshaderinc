// The crash zone's pictures and corners hold light as it is; the haze is laid over them here and the result is written the way
// the screen wants it (the Compatibility renderer takes unlit colours as they will be shown).
const vec3 haze_c = vec3(0.27, 0.32, 0.38);
vec3 shown(vec3 c, float far, bool screen) {
	c = mix(haze_c, c * vec3(0.66, 0.67, 0.68), exp(-far * 0.00036));
	return screen ? mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-5)), vec3(0.416666667)) - 0.055, step(0.0031308, c)) : c;
}
