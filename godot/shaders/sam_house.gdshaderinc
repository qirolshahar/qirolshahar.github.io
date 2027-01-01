// What makes a front a real house: weather on its walls, and glass with something behind it and the street in it.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray panes : filter_nearest, repeat_disable;             // the window every point of a front belongs to: left, right, foot, head
uniform sampler2DArray behind : filter_linear_mipmap, repeat_disable;      // the finished rooms, seen through their own windows
uniform sampler2D ring : filter_linear_mipmap, repeat_enable;              // a street all round: what glass mirrors

float dice(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// dust, rain and old paint: `along` and `up` in metres on the wall, `on_ground`: the wall stands on the ground here
vec3 weather(vec3 base, float along, float up, float seed, float on_ground, float flat_part) {
	vec2 at = vec2(along, up) + seed * vec2(37.0, 11.0);
	float big = texture(noise, at * 0.021).r - 0.5;
	float mid = texture(noise, at * vec2(0.093, 0.071) + 0.31).g - 0.5;
	float run = texture(noise, vec2(at.x * 0.33, at.y * 0.013 + seed)).b - 0.5;                 // where the rain runs down
	float fine = texture(noise, vec2(at.x * 1.31, at.y * 0.047)).r - 0.5;
	float grain = texture(noise, at * 0.71).g - 0.5;
	float soot = clamp(0.10 + 0.9 * (run * 0.9 + fine * 0.5 + big * 0.5), 0.0, 0.55) * flat_part;
	base *= 1.0 + 0.34 * big + 0.22 * mid + 0.16 * grain;                                      // no paint is one colour for long
	base = mix(base, base * vec3(0.60, 0.545, 0.47), soot);
	base = mix(base, vec3(dot(base, vec3(0.33))) * vec3(1.03, 0.97, 0.86), 0.10);
	if (on_ground > 0.0) {
		float h = up + 0.55 * mid + 0.35 * fine;
		float low = 1.0 - smoothstep(0.10, 0.85, h);
		base = mix(base, vec3(0.150, 0.125, 0.092) * (0.8 + 0.8 * grain) + base * 0.42, low * 0.62 * on_ground);     // splashes and dust from the pavement
		base *= mix(1.0, 0.62, (1.0 - smoothstep(0.0, 0.10, up)) * on_ground);
	}
	return base;
}

// what the pane throws back: the houses, trees and sky across the street; a pane is never quite flat
vec3 mirrored_street(vec3 look, vec3 n, vec3 side, vec2 at, float seed, float open) {
	float wob = texture(noise, at * 0.19 + seed).r - 0.5;
	float wob2 = texture(noise, at * 0.23 - seed).g - 0.5;
	vec3 rd = reflect(-look, normalize(n + side * ((seed - 0.5) * 0.05 + wob * 0.05) + vec3(0.0, wob2 * 0.04 + (fract(seed * 7.0) - 0.5) * 0.02, 0.0)));
	float az = atan(rd.x, -rd.z) / 6.2831853 + (at.x * 0.004 + seed * 0.13);
	float el = asin(clamp(rd.y, -1.0, 1.0)) * 57.29578;
	vec3 c = dec(textureLod(ring, vec2(az, clamp((48.0 - el) / 62.0, 0.01, 0.99)), 1.0).rgb);
	c = c * (sky_c / vec3(0.31, 0.37, 0.47)) * 1.25;
	return mix(c, sky_of(rd), smoothstep(20.0, 34.0, el)) * (0.30 + 0.70 * min(open * 1.5, 1.0));
}

// a flat's or an office's window: tulle, a blind, or a dim room; `q`: place in the window 0..1, `m` its size in metres,
// `dir`: the way of the eye, x along the wall, y up, z into the house
vec3 room_behind(vec2 q, vec2 m, vec3 dir, float seed, vec3 daylight) {
	float kind = fract(seed * 13.7);
	vec2 at = (q - 0.5) * m;
	vec2 slope = dir.xy / max(dir.z, 0.12);
	// the room: four metres deep, its ceiling and floor lit from the window
	float deep = 3.6 + 2.0 * fract(seed * 5.3);
	vec2 far_ = at + slope * deep;
	float roomh = m.y * 0.5 + 0.55;
	float t = deep;
	vec3 c = mix(vec3(0.30, 0.27, 0.22), vec3(0.24, 0.27, 0.27), fract(seed * 3.1)) * 0.16;
	c *= 0.85 + 0.3 * step(0.35, fract(far_.x * 0.23 + seed));                                   // (cupboards and pictures: only a hint)
	if (far_.y > roomh) { t = (roomh - at.y) / slope.y; c = vec3(0.42, 0.41, 0.38) * 0.55 * exp(-t * 0.42); }
	else if (far_.y < -roomh - 0.5) { t = (-roomh - 0.5 - at.y) / slope.y; c = vec3(0.24, 0.17, 0.11) * 0.75 * exp(-t * 0.35); }
	c *= daylight;
	float hem = 1.0;                                                                             // how far up the cloth hangs
	if (kind < 0.52) {
		// tulle, pulled aside by as much as whoever lives here likes
		float gap = kind < 0.30 ? 0.0 : (kind - 0.30) * 1.9;
		vec2 p = at + slope * 0.12;
		float x = p.x / m.x;
		float cloth = smoothstep(gap * 0.5, gap * 0.5 + 0.03, abs(x + (fract(seed * 9.1) - 0.5) * 0.3) + (gap > 0.0 ? 0.0 : 1.0));
		float fold = 0.5 + 0.5 * sin(p.x * 46.0 + 5.0 * sin(p.x * 9.0 + seed * 40.0) + p.y * 0.8);
		vec3 white = mix(vec3(0.52, 0.50, 0.45), vec3(0.50, 0.43, 0.32), step(0.8, fract(seed * 21.0)));
		c = mix(c, white * daylight * (0.36 + 0.34 * fold) * (0.8 + 0.2 * q.y), cloth * 0.84);
	} else if (kind < 0.70) {
		// slats, let down some way
		vec2 p = at + slope * 0.06;
		float down = 0.25 + 0.75 * fract(seed * 31.0);
		float slat = fract(p.y / 0.045);
		float w = clamp(fwidth(p.y) / 0.045, 0.0, 1.0);
		float s = mix(smoothstep(0.0, 0.35, slat) * (1.0 - smoothstep(0.72, 1.0, slat)), 0.62, w);
		c = mix(c, vec3(0.50, 0.49, 0.46) * daylight * (0.18 + 0.52 * s), step(1.0 - down, p.y / m.y + 0.5));
	}
	return c;
}

// a shop's: one of the game's own rooms, as deep as it is
vec3 shop_behind(vec2 at, vec3 dir, float layer) {
	vec2 slope = dir.xy / max(dir.z, 0.10);
	vec2 p = slope + at / 6.5;
	vec2 uv = vec2(0.5 + 0.5 * p.x / 1.068, 0.5 - 0.5 * (p.y + 0.05) / 0.601);
	float out_ = max(abs(uv.x - 0.5), abs(uv.y - 0.5)) - 0.5;
	uv.x = 1.0 - abs(1.0 - abs(uv.x));
	uv = clamp(uv, vec2(0.004), vec2(0.996));
	vec3 c = dec(texture(behind, vec3(uv, layer)).rgb);
	return c * (1.0 - 0.55 * smoothstep(0.0, 0.8, out_));
}

// ---- what in a front has a colour of its own: the paint is for the wall, not for the pipe, the door or the window
uniform sampler2DArray trim : filter_linear_mipmap, repeat_enable;      // r: no wall, g: doors and gates, b: frames of windows
uniform float door_l[64];                               // how light they are in the picture (0: they stay as they are there)
uniform float frame_l[64];
const vec3 DOORS[8] = vec3[8](vec3(0.050, 0.195, 0.098), vec3(0.050, 0.190, 0.352), vec3(0.150, 0.066, 0.040), vec3(0.069, 0.262, 0.250), vec3(0.150, 0.028, 0.026), vec3(0.070, 0.078, 0.086), vec3(0.620, 0.620, 0.580), vec3(0.254, 0.136, 0.056));
// one number for a house, the same for its near shape and its far picture (the paint comes in 63 steps)
float house_no(vec3 c) {
	vec3 k = floor(clamp(c / 1.5, 0.0, 1.0) * 63.0 + 0.5);
	return floor(mod(k.r * 7.0 + k.g * 13.0 + k.b * 29.0, 64.0)) / 64.0;
}
vec3 dressed(vec3 pic, vec3 paint, vec3 m, float glass, int l, int code, float house) {
	vec3 c = pic * mix(paint, vec3(1.0), max(m.r, smoothstep(0.02, 0.30, glass)));
	if (code > 0) {
		float g = dot(pic, vec3(0.30, 0.59, 0.11));
		if (door_l[l] > 0.0) c = mix(c, DOORS[int(house * 7.99)] * clamp(g / door_l[l], 0.25, 1.9), m.g);
		vec3 f = code == 1 ? vec3(0.66, 0.66, 0.63) : code == 2 ? vec3(0.150, 0.066, 0.036) : house < 0.45 ? vec3(0.110, 0.280, 0.440) : house < 0.75 ? vec3(0.110, 0.270, 0.170) : vec3(0.090, 0.095, 0.100);
		if (frame_l[l] > 0.0) c = mix(c, f * clamp(g / frame_l[l], 0.25, 1.5), m.b * (1.0 - glass));
	}
	return c;
}
