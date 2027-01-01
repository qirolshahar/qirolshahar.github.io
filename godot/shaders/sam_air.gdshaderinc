// Samarkand's light and air. Sun, shade, skylight and lamps are worked out beforehand in Blender for one place of the sun,
// in the south-east, 39 degrees up. When it stands elsewhere, its shade comes from the sheet that scripts/sunway.gd draws.
const vec3 sun_was = vec3(0.6862, 0.6293, 0.3649);
uniform vec3 to_sun = vec3(0.6862, 0.6293, 0.3649);
uniform float turned = 0.0;                           // 0: the baked pictures hold .. 1: the sheet does
uniform float turn_by = 0.0;                          // how far round the sun has gone from there, radians
uniform sampler2D sun_sheet : filter_linear, repeat_disable;
uniform vec4 sun_near = vec4(0.0, 0.0, 512.0, 1024.0);          // its two pictures: the corner in the world, metres across, texels across
uniform vec4 sun_far = vec4(0.0, 0.0, 2560.0, 1024.0);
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
	float k = exp(-pow(d / haze_far, 1.42));          // (clear near by, thick on the horizon)
	float x = max(dot(v / max(d, 0.001), to_sun), 0.0);
	x *= x; x *= x;
	return vec4((haze_c + haze_s * x) * (1.0 - k), k);
}
vec3 dec(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
// the light renderer takes a shader's colour as a screen colour and squares it up itself, the full one takes light as it is
vec3 seen(vec3 c, bool screen) {
	return screen ? max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0)) : c;
}
// a painted roof after some years in this sun: the paint pales, rust and dust come through; grain: 0..1, its blotches
// what a wall in the shade gets: half of it blue sky, the other half the warm ground before it (else yellow brick turns green)
const vec3 BOUNCE = vec3(1.14, 1.0, 0.85);
// light in the shade: of the open sky as much as the place sees of it (a), and what sunlit walls and ground around throw into every corner
// (the darkest yard between two houses still has about a tenth of the light of the street before it)
float corner(float a) { return 0.36 + 0.64 * a; }
vec3 thrown() { return sun_c * 0.05; }
vec3 rusted(vec3 c, float grain) {
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	float red = clamp((c.r - max(c.g, c.b) * 1.25) / max(c.r, 0.02), 0.0, 1.0);
	c = mix(c, vec3(g) * vec3(1.10, 1.02, 0.90), 0.10);
	// red tin and tiles: terracotta, brick and rust by turns, never the red of a toy
	vec3 old = mix(vec3(0.340, 0.128, 0.068), vec3(0.262, 0.138, 0.090), smoothstep(0.35, 0.65, grain)) * (0.42 + 3.0 * g);
	return mix(c, old, smoothstep(0.12, 0.55, red) * smoothstep(0.40, 0.75, grain) * 0.45) * vec3(0.98, 0.96, 0.93);
}
vec3 sky_of(vec3 d) {                                 // a plain sky for windows, water and wet streets
	float u = max(d.y, 0.0);
	float x = max(dot(d, to_sun), 0.0);
	return mix(haze_c * 1.05, sky_c * vec3(0.42, 0.55, 0.80), smoothstep(0.0, 0.55, u)) + haze_s * pow(x, 24.0) * 1.6;
}

// ---- the shade of a sun that has moved on
vec2 sheet_height(vec2 p, vec4 box, int row) {         // up to what height a spot lies in the shade of houses (x) and of crowns (y)
	vec2 t = clamp((p - box.xy) / box.z * box.w - 0.5, vec2(0.0), vec2(box.w - 1.001));
	ivec2 i = ivec2(t);
	vec2 f = t - vec2(i);
	i.y += row * int(box.w);
	vec4 a = floor(texelFetch(sun_sheet, i, 0) * 255.0 + 0.5);
	vec4 b = floor(texelFetch(sun_sheet, i + ivec2(1, 0), 0) * 255.0 + 0.5);
	vec4 c = floor(texelFetch(sun_sheet, i + ivec2(0, 1), 0) * 255.0 + 0.5);
	vec4 d = floor(texelFetch(sun_sheet, i + ivec2(1, 1), 0) * 255.0 + 0.5);
	const vec4 m = vec4(2.56, 0.01, 2.56, 0.01);
	a *= m; b *= m; c *= m; d *= m;
	return mix(mix(vec2(a.x + a.y, a.z + a.w), vec2(b.x + b.y, b.z + b.w), f.x), mix(vec2(c.x + c.y, c.z + c.w), vec2(d.x + d.y, d.z + d.w), f.x), f.y) - 200.0;
}
float near_share(vec2 p, vec3 eye) { return 1.0 - smoothstep(0.29, 0.36, distance(p, eye.xz) / sun_near.z); }
bool in_far(vec2 p) { vec2 q = (p - sun_far.xy) / sun_far.z; return all(greaterThan(q, vec2(0.002))) && all(lessThan(q, vec2(0.998))); }
const float LEAFY = 0.22;                             // what comes through a crown
// something above the ground that looks along n
float sun_in_air(vec3 p, vec3 n, vec3 eye) {
	float k = near_share(p.xz, eye);
	float s = 1.0;
	if (k < 1.0 && in_far(p.xz)) {
		vec3 q = p + n * 3.2;
		vec2 v = smoothstep(vec2(-1.2), vec2(1.2), q.y - sheet_height(q.xz, sun_far, 1));
		s = v.x * mix(LEAFY, 1.0, v.y);
	}
	if (k > 0.0) {
		vec3 q = p + n * 1.05;
		vec2 v = smoothstep(vec2(-0.30), vec2(0.30), q.y - sheet_height(q.xz, sun_near, 0));
		s = mix(s, v.x * mix(LEAFY, 1.0, v.y), k);
	}
	return s;
}
// the open ground
float sun_on_ground(vec3 p, vec3 eye) {
	float k = near_share(p.xz, eye);
	float s = 1.0;
	if (k < 1.0 && in_far(p.xz)) {
		vec2 v = textureLod(sun_sheet, (clamp((p.xz - sun_far.xy) / sun_far.z, vec2(0.001), vec2(0.999)) + 1.0) * 0.5, 0.0).rg;
		s = v.x * mix(LEAFY, 1.0, v.y);
	}
	if (k > 0.0) {
		vec2 v = textureLod(sun_sheet, clamp((p.xz - sun_near.xy) / sun_near.z, vec2(0.001), vec2(0.999)) * 0.5 + vec2(0.5, 0.0), 0.0).rg;
		v.x = smoothstep(0.28, 0.72, v.x);
		s = mix(s, v.x * mix(LEAFY, 1.0, v.y), k);
	}
	return s;
}
float day_air(float baked, vec3 p, vec3 n, vec3 eye) { return turned > 0.0 ? mix(baked, sun_in_air(p, n, eye), turned) : baked; }
float day_ground(float baked, vec3 p, vec3 eye) { return turned > 0.0 ? mix(baked, sun_on_ground(p, eye), turned) : baked; }
// the houses alone (a tree's own crown and its neighbours are in its baked light)
float past_houses(float baked, vec3 p, vec3 eye) {
	if (turned <= 0.0) return baked;
	float k = near_share(p.xz, eye);
	float s = 1.0;
	if (k > 0.5) s = smoothstep(-0.6, 0.6, p.y - sheet_height(p.xz, sun_near, 0).x);
	else if (in_far(p.xz)) s = smoothstep(-1.5, 1.5, p.y - sheet_height(p.xz, sun_far, 1).x);
	return mix(baked, s, turned);
}
// four numbers of six bits each in one float (the light renderer hands over no more than the first byte of four)
float one_of(float v, int i) {
	const vec4 up = vec4(1.0, 0.015625, 0.000244140625, 0.000003814697265625);
	return mod(floor(v * up[i]), 64.0) / 63.0;
}
// a tree's light is known for sixteen turns of it: the one it stands in, and as far on as the sun has gone round
float of_sixteen(float k, vec4 a) {
	k = mod(k + turn_by * 2.546479 + 16.0, 16.0);
	int i = int(k) & 15;
	int j = (i + 1) & 15;
	return mix(one_of(a[i >> 2], i & 3), one_of(a[j >> 2], j & 3), fract(k));
}
