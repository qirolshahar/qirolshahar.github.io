shader_type spatial;
// Central Asian surfaces for the landmarks and the tile bands of the city's blocks, drawn from world position
// (triplanar), so any box or cylinder can wear them without UVs.
// mode 0: baked brick laid in a basket-weave (hazorbof), 1: glazed tile (girih stars, cobalt and turquoise),
// 2: the dark, deep arch of a portal, 3: plain ganch plaster.
render_mode cull_back;

uniform int mode = 1;
uniform vec3 base_col : source_color = vec3(0.79, 0.64, 0.45);
uniform float cell = 0.7;
uniform float night = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// an eight-pointed star in a square cell, with a thin light outline: the most common girih motif
vec3 girih(vec2 uv, out float gloss) {
	vec2 c = fract(uv) - 0.5;
	vec2 id = floor(uv);
	float r = length(c);
	float a = atan(c.y, c.x);
	float star = 0.30 + 0.07 * cos(8.0 * a);
	float diamond = abs(c.x) + abs(c.y);
	vec3 cobalt = vec3(0.05, 0.14, 0.42);
	vec3 turq = vec3(0.10, 0.55, 0.62);
	vec3 white = vec3(0.88, 0.86, 0.8);
	vec3 ochre = vec3(0.78, 0.6, 0.22);
	vec3 col = cobalt;
	// the cross-shaped tiles between the stars
	if (diamond > 0.62) col = turq;
	if (r < star) col = turq;
	if (r < star * 0.55) col = white;
	if (r < star * 0.22) col = ochre;
	float line = min(abs(r - star), abs(diamond - 0.62));
	col = mix(white, col, smoothstep(0.012, 0.03, line));
	col *= 0.9 + 0.2 * hash(id);
	gloss = 1.0;
	return col;
}

void fragment() {
	vec3 n = abs(wnrm);
	// the face's own 2D coordinates: along the wall and up (or the ground plane for tops)
	vec2 uv = n.y > 0.7 ? wpos.xz : (n.x > n.z ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y));
	vec3 col = base_col;
	float rough = 0.85;
	float spec = 0.4;
	vec3 emis = vec3(0.0);
	if (mode == 0) {
		// hazorbof: pairs of bricks, alternately lying and standing, in a light mortar
		vec2 q = uv / vec2(0.5, 0.5);
		vec2 id = floor(q);
		vec2 f = fract(q);
		bool flip = mod(id.x + id.y, 2.0) > 0.5;
		vec2 g = flip ? f.yx : f;
		float course = fract(g.y * 2.0);
		float joint = step(course, 0.12) + step(fract(g.x), 0.06);
		col = base_col * (0.82 + 0.3 * hash(id * 2.0 + floor(g.y * 2.0)));
		col = mix(col, base_col * 1.25 + 0.08, clamp(joint, 0.0, 1.0) * 0.7);
		col *= 0.9 + 0.15 * noise(uv * 0.4);
		rough = 0.92;
	} else if (mode == 1) {
		float gloss;
		col = girih(uv / cell, gloss);
		col *= 0.92 + 0.12 * noise(uv * 0.5);
		rough = 0.22;
		spec = 0.7;
	} else if (mode == 2) {
		// the portal's deep arch: dark at the back, a little turquoise stalactite work suggested near the top
		col = base_col * 0.35;
		float stal = step(0.5, fract(uv.x * 1.2 + floor(uv.y * 1.5) * 0.5)) * smoothstep(0.0, 4.0, fract(uv.y * 0.08) * 4.0);
		col = mix(col, vec3(0.1, 0.4, 0.46) * 0.6, stal * 0.3);
		rough = 0.9;
	} else {
		col = base_col * (0.92 + 0.1 * noise(uv * 0.8) + 0.04 * noise(uv * 7.0));
		rough = 0.9;
	}
	// dirt at the foot of the walls
	col *= 0.8 + 0.2 * smoothstep(0.0, 4.0, wpos.y);
	// at night the landmarks are floodlit from below: warm light fading up the walls
	emis += col * night * (0.55 - 0.35 * smoothstep(0.0, 22.0, wpos.y)) * vec3(1.0, 0.82, 0.6);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = emis;
}
