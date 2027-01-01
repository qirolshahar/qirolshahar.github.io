// The light of the rest of the city, worked out beforehand for the sun of 9:35 (tools/samarkand/blender/outer/light.py):
// red up to how many tenths of a metre above the ground a place lies in the shade, green how open it is, blue how much of the
// ground there is in the sun; soft_map: red how green it is, green the light of the street lamps.
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D soft_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D land_map : filter_linear, repeat_disable;             // how high the ground is, a number for every 20 m
uniform vec4 land_box = vec4(0.0, 0.0, 20.0, 1.0);                     // its corner, metres from one to the next
float land(vec2 p) {
	vec2 g = (p - land_box.xy) / land_box.z;
	ivec2 i = ivec2(floor(g));
	vec2 f = g - vec2(i);
	float r = texelFetch(land_map, i + ivec2(1, 0), 0).r;
	float d = texelFetch(land_map, i + ivec2(0, 1), 0).r;
	if (f.x + f.y < 1.0) {
		float a = texelFetch(land_map, i, 0).r;
		return a + (r - a) * f.x + (d - a) * f.y;
	}
	float b = texelFetch(land_map, i + ivec2(1, 1), 0).r;
	return b + (d - b) * (1.0 - f.x) + (r - b) * (1.0 - f.y);
}
vec3 light_at(vec2 p) {
	vec2 q = (p - area.xy) / area.zw;
	vec2 t = textureLod(light_map, q, 0.0).rg;
	return vec3(t.r * 25.5, t.g, textureLod(soft_map, q, 0.0).g);
}
