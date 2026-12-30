// What the road bridge into Shirin throws on all that lies round it: worked out beforehand (tools/shirin/film/bridge.py).
uniform sampler2D br_under : filter_linear, repeat_disable;          // r sun, g sky on the river and the land beneath it
uniform sampler2D br_deck : filter_linear, repeat_disable;           // the same on the roadway and the footways
// metres across (to the east) and along the bridge, from the middle of its span over the highway
vec2 on_bridge(vec3 w) {
	vec2 e = vec2(w.x - 3809.71, -(w.z + 5362.09));
	return vec2(e.x * 0.96849 - e.y * 0.24904, e.x * 0.24904 + e.y * 0.96849);
}
uniform sampler2D river : filter_linear, repeat_disable, hint_default_white;   // tools/shirin/film/river.py
float from_water(vec2 br) {                                          // metres to the water's edge, less than nothing in it
	vec2 q = (br - vec2(-5900.0, 0.0)) / vec2(8900.0, 1252.0);
	vec2 e = min(q, 1.0 - q);
	return min(e.x, e.y) < 0.0 ? 40.0 : (textureLod(river, q, 0.0).r - 0.5) * 80.0;
}
vec2 beneath(vec2 br) {                                              // sun and sky under and beside the bridge, 1 further off
	vec2 q = (br - vec2(-80.0, -344.0)) / vec2(128.0, 864.0);
	vec2 e = min(q, 1.0 - q) * vec2(128.0, 864.0);
	float in_ = clamp(min(e.x, e.y) / 6.0, 0.0, 1.0);
	// (the sunlit ground all round throws some light in under it)
	return in_ <= 0.0 ? vec2(1.0) : mix(vec2(1.0), textureLod(br_under, q, 0.0).rg * vec2(1.0, 0.58) + vec2(0.0, 0.42), in_);
}
vec2 on_deck(vec2 br) {                                             // (past its northern end the road lies open to the sky)
	vec2 l = textureLod(br_deck, (br - vec2(-15.0, -332.0)) / vec2(30.0, 832.0), 0.0).rg;
	return mix(l, vec2(1.0, 0.94), smoothstep(490.0, 496.0, br.y));
}
// the light of its own lamps: every 36 m over both edges, 9.8 m up
float bridge_lamps(vec2 br, float up, vec3 n) {
	float s = 0.0;
	float k = floor((br.y + 312.0) / 36.0);
	for (float i = 0.0; i < 2.0; i++) {
		float y = -312.0 + 36.0 * (k + i);
		if (y < -330.0 || y > 494.0) continue;
		for (float x = -11.85; x < 12.0; x += 23.7) {
			if (x < 0.0 && y > 113.0 && y < 211.0) continue;
			vec3 d = vec3(x - br.x, y - br.y, 9.85 - up);
			float r2 = dot(d, d);
			float c = max(dot(d, n), 0.0) / sqrt(r2);
			s += 97.0 / r2 * c * smoothstep(0.05, 0.45, d.z / sqrt(r2));
		}
	}
	return s;
}
