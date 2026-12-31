// Heights in two bytes, a centimetre fine: xy what is solid, zw what is a crown.
vec2 pack16(float h) {
	float v = clamp((h + 200.0) * 100.0, 0.0, 65535.0);
	float hi = floor(v / 256.0);
	return vec2(hi, floor(v - hi * 256.0)) / 255.0;
}
vec2 unpack16(vec4 c) {
	c = floor(c * 255.0 + 0.5);
	return vec2(c.r * 256.0 + c.g, c.b * 256.0 + c.a) * 0.01 - 200.0;
}
// t: in texels of a picture `n` wide that lies at `from` in the texture
vec2 shade_height(sampler2D m, vec2 t, ivec2 from, int n) {
	t -= 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = t - vec2(i);
	ivec2 a = clamp(i, ivec2(0), ivec2(n - 1)) + from;
	ivec2 b = clamp(i + 1, ivec2(0), ivec2(n - 1)) + from;
	return mix(mix(unpack16(texelFetch(m, a, 0)), unpack16(texelFetch(m, ivec2(b.x, a.y), 0)), f.x),
		mix(unpack16(texelFetch(m, ivec2(a.x, b.y), 0)), unpack16(texelFetch(m, b, 0)), f.x), f.y);
}
