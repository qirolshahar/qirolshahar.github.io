shader_type sky;
// The photographed sky over the crash zone with the far mountains; the picture holds (colour / 2) ^ (1 / 2.2) of the upper half.
uniform sampler2D pano : filter_linear, repeat_enable;
uniform vec3 land = vec3(0.36, 0.33, 0.27);
uniform float gain = 1.0;

void sky() {
	float up = asin(clamp(EYEDIR.y, -1.0, 1.0)) / 1.5707963;
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / 6.2831853 + 0.5, clamp(1.0 - up, 0.0005, 0.9985));
	vec3 c = pow(textureLod(pano, uv, 0.0).rgb, vec3(2.2)) * 2.0;
	// what the cars mirror and what lights their shaded side is the sky as it was reckoned with
	c = AT_CUBEMAP_PASS ? mix(c, land, smoothstep(0.0, 0.012, -up)) : mix(c * gain, land, smoothstep(0.0, 0.012, -up));
	COLOR = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-5)), vec3(0.416666667)) - 0.055, step(0.0031308, c));      // (the Compatibility renderer shows a sky's colours as they are given)
}
