// The pictures of light on Samarkand's ground, for whatever moves over it: the old town, the southern quarter, and the
// station road in the north, whose picture is a sheet of patches (one for each 240 m of it, where the road runs).
uniform sampler2D sun_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
uniform sampler2D sun_south : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_south : filter_linear_mipmap, repeat_disable;
uniform vec4 area_south = vec4(-1200.0, 1120.0, 2540.0, 680.0);
uniform sampler2D sun_north : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_north : filter_linear_mipmap, repeat_disable;
uniform sampler2D patches : filter_nearest, repeat_disable;      // for each 240 m: the corner its patch is laid from, and the sheet's size in metres
uniform vec4 area_north = vec4(-3360.0, -3860.0, 15.0, 12.0);    // the first piece's corner, how many there are
uniform vec4 deck_line[2];                                       // the bridges with a street below: from .. to
uniform vec4 deck_size[2];                                       // half its width, the height under which one is below it
vec3 light_at(vec2 s, vec2 p, float y) {                          // the sun at s, the sky and the lamps at p
	vec2 dx = dFdx(p), dy = dFdy(p);
	if (p.y > area_south.y)
		return vec3(textureGrad(sun_south, (s - area_south.xy) / area_south.zw, dx / area_south.zw, dy / area_south.zw).r, textureGrad(amb_south, (p - area_south.xy) / area_south.zw, dx / area_south.zw, dy / area_south.zw).rg);
	if (p.y < area.y) {
		for (int i = 0; i < 2; i++) {
			vec2 way = deck_line[i].zw - deck_line[i].xy;
			float l = length(way);
			way /= max(l, 0.01);
			vec2 v = p - deck_line[i].xy;
			float t = dot(v, way);
			if (y < deck_size[i].y && t > 0.0 && t < l && abs(v.x * way.y - v.y * way.x) < deck_size[i].x) return vec3(0.0, 0.42, 0.0);
		}
		vec4 w = texelFetch(patches, clamp(ivec2((p - area_north.xy) / 240.0), ivec2(0), ivec2(area_north.zw) - 1), 0);
		if (w.z < 1.0) return vec3(1.0, 0.68, 0.0);
		return vec3(textureGrad(sun_north, (s - w.xy) / w.zw, dx / w.zw, dy / w.zw).r, textureGrad(amb_north, (p - w.xy) / w.zw, dx / w.zw, dy / w.zw).rg);
	}
	return vec3(textureGrad(sun_map, (s - area.xy) / area.zw, dx / area.zw, dy / area.zw).r, textureGrad(amb_map, (p - area.xy) / area.zw, dx / area.zw, dy / area.zw).rg);
}
