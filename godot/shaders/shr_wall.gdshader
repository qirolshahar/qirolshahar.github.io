shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
// Shirin's fronts. UV: metres along the wall and above its foot; UV2: what it is, the house's own number; COLOR: tint, skylight.
// 0 white panel 1 glass between white floors 2 white grid of flats 3 dark slab 4 curtain wall 5 gold lattice 6 silver fins 7 roof
// 8 lit loggia 9 shop front 10 coral deck 11 diamond shell 12 concrete 13 veins of blue glass 14 rail, metal 15 train
// 16 round towers: dark mirror glass, fine white floors 17 clipped hedge 18 blue petals of glass 19 white steel truss before blue glass 20 a shop's name
// houses with colours of their own: 21 brick, tall windows 22 ribbons of windows with panels between 23 frames two storeys high 24 tinted glass (COLOR: the glass) 25 a lamp's glass.
// UV2.y of 2, 3, 21..24 holds the second colour too: (its number in ACC + chance) / 16
#include "res://shaders/shr_light.gdshaderinc"
uniform sampler2D names : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 wp;
varying vec3 wn;
varying vec4 haze;
varying flat float kind;
varying flat float seed;
void vertex() {
	kind = floor(UV2.x);
	seed = UV2.y;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	haze = air(wp, CAMERA_POSITION_WORLD);
}
const vec3 ACC[16] = vec3[16](vec3(1.24, 1.23, 1.19), vec3(0.90, 0.37, 0.19), vec3(1.20, 0.76, 0.36), vec3(0.64, 0.35, 0.165), vec3(0.16, 0.52, 0.56), vec3(0.56, 0.87, 1.20),
	vec3(0.17, 0.18, 0.20), vec3(1.16, 0.40, 0.24), vec3(0.52, 0.68, 0.44), vec3(0.60, 0.19, 0.12), vec3(0.10, 0.19, 0.38), vec3(0.92, 0.44, 0.20), vec3(1.08, 0.84, 0.58), vec3(1.22, 1.09, 0.86),
	vec3(0.72, 0.88, 0.30), vec3(0.42, 0.20, 0.30));
float bar(float d, float half_, float w) { return clamp((half_ - abs(d)) / w + 0.5, 0.0, 1.0); }
// a room seen through the glass: q metres in its cell (from the cell's left foot), c the cell's size, e the look in the wall's frame
vec3 room(vec2 q, vec2 c, vec3 e, vec2 id, float deep, out float lit) {
	vec3 d = vec3(e.xy, max(-e.z, 0.05));
	vec3 inv = 1.0 / (abs(d) + 1e-4);
	float tx = (d.x > 0.0 ? c.x - q.x : q.x) * inv.x;
	float ty = (d.y > 0.0 ? c.y - q.y : q.y) * inv.y;
	float tz = deep * inv.z;
	float t = min(tx, min(ty, tz));
	vec3 p = vec3(q, 0.0) + d * t;
	float r = dice(id + seed * 71.0);
	float r2 = dice(id * 1.7 + seed * 13.0 + 5.0);
	vec3 wall = mix(vec3(0.42, 0.38, 0.33), vec3(0.30, 0.33, 0.36), r2);
	vec3 col = wall * 0.75;
	float up = 0.0;
	if (ty <= tx && ty <= tz) {
		up = d.y > 0.0 ? 1.0 : 0.0;
		col = d.y > 0.0 ? vec3(0.55) : vec3(0.20, 0.15, 0.11);
	} else if (tz < tx) {
		col = wall * (p.y < 0.9 && fract(p.x * 0.31 + r) < 0.62 ? 0.42 : 1.0);
		col = mix(col, vec3(0.10, 0.14, 0.17), step(0.72, fract(p.x * 0.23 + r2)) * step(1.1, p.y) * step(p.y, 2.0));
	}
	float in_ = exp(-p.z * 0.42);
	lit = step(0.56, r) * night * (0.45 + 0.75 * fract(r * 57.0));
	vec3 day = (sky_c * 1.1 + sun_c * 0.16) * in_ * 0.62;
	vec3 lamp = mix(vec3(1.0, 0.70, 0.40), vec3(0.95, 0.92, 0.84), step(0.7, r2)) * (0.42 + 0.5 * up * step(0.3, fract(p.x * 0.4)) );
	float open = 0.22 + 0.5 * fract(r * 7.7);
	float drape = step(q.x / c.x, open * 0.5) + step(1.0 - q.x / c.x, open * 0.4 * step(0.4, r2));
	vec3 o = col * (day + lamp * (lit * 0.85 + 0.05 * step(0.72, r) * (1.0 - night)));
	vec3 cloth = mix(vec3(0.62, 0.60, 0.55), vec3(0.38, 0.36, 0.34), r2) * (0.82 + 0.18 * sin(q.x * 34.0));
	return mix(o, cloth * (sky_c * 0.55 + sun_c * 0.12 + lamp * lit * 0.35), clamp(drape, 0.0, 1.0) * step(0.35, r2) * 0.9);
}
// a shop behind its glass: shelves full of goods, lamps along the ceiling, figures or a table in the window
vec3 shop(vec2 q, vec2 c, vec3 e, vec2 id, float fade) {
	vec3 d = vec3(e.xy, max(-e.z, 0.06));
	vec3 inv = 1.0 / (abs(d) + 1e-4);
	float deep = 6.0;
	float tx = (d.x > 0.0 ? c.x - q.x : q.x) * inv.x;
	float ty = (d.y > 0.0 ? c.y - q.y : q.y) * inv.y;
	float tz = deep * inv.z;
	float t = min(tx, min(ty, tz));
	vec3 p = vec3(q, 0.0) + d * t;
	float r = dice(id + seed * 71.0);
	float r2 = dice(id * 1.7 + seed * 13.0 + 5.0);
	vec3 wall = r < 0.30 ? vec3(0.74, 0.70, 0.62) : r < 0.55 ? vec3(0.42, 0.26, 0.14) : r < 0.80 ? mix(vec3(0.50, 0.64, 0.60), vec3(0.72, 0.50, 0.42), r2) : vec3(0.15, 0.16, 0.19);
	vec3 col;
	float lamp = 1.0;
	if (ty <= tx && ty <= tz) {
		if (d.y > 0.0) { col = vec3(0.62); lamp += 3.2 * step(abs(fract(p.x / 1.5) - 0.5), 0.055) * step(0.2, fract(p.z * 0.55)); }
		else { col = r2 < 0.5 ? vec3(0.40, 0.30, 0.20) * (0.85 + 0.3 * dice(vec2(floor(p.x / 0.14), floor(p.z / 1.1)))) : vec3(0.46, 0.45, 0.43); }
	} else {
		// goods on shelves, along the back and the sides
		float a = tz < tx ? p.x : p.z;
		float big_ = fract(r * 23.0);
		float row = 0.40 + 0.42 * step(0.45, big_);
		vec2 s = vec2(a / (0.10 + 0.50 * big_ * big_), (p.y - 0.25) / row);
		float on = step(0.0, s.y) * step(s.y * row, 2.3) * step(0.14, fract(a * 0.21 + r)) ;
		vec2 k = floor(s);
		float h = dice(k + id * 3.0);
		vec3 good = h < 0.22 ? vec3(0.70, 0.66, 0.58) : h < 0.40 ? vec3(0.46, 0.14, 0.10) : h < 0.56 ? vec3(0.14, 0.24, 0.38) : h < 0.72 ? vec3(0.62, 0.44, 0.20) : h < 0.86 ? vec3(0.20, 0.32, 0.20) : vec3(0.10, 0.10, 0.12);
		good = mix(good, vec3(0.55, 0.50, 0.44), 0.6 * step(0.5, fract(r2 * 9.0)));
		float item = step(fract(s.y), 0.50 + 0.36 * fract(h * 17.0)) * step(0.10, fract(s.x));
		col = mix(wall, mix(wall * 0.55, mix(good, wall, fade * 0.5), item), on * 0.9);
		lamp += 0.5 * smoothstep(3.6, 1.6, abs(p.y - 2.4));
	}
	col *= lamp * (0.62 + 0.38 * exp(-p.z * 0.16));
	// what stands in the window itself
	vec2 f = q + d.xy * inv.z * 0.8;
	if (f.x > 0.0 && f.x < c.x && f.y > 0.0) {
		float m = mod(f.x, 1.5) - 0.75;
		float n_ = floor(f.x / 1.5);
		float h = dice(vec2(n_, id.x * 3.0 + seed * 9.0));
		vec3 cloth = h < 0.3 ? vec3(0.62, 0.10, 0.09) : h < 0.55 ? vec3(0.09, 0.16, 0.32) : h < 0.8 ? vec3(0.72, 0.66, 0.56) : vec3(0.05);
		if (r2 < 0.42 && h < 0.78) {
			float y = f.y - 0.25;
			float half_ = y < 0.85 ? 0.10 + 0.05 * y : y < 1.42 ? 0.20 - 0.10 * abs(y - 1.3) : y < 1.50 ? 0.05 : 0.09 * sqrt(max(1.0 - pow((y - 1.62) / 0.13, 2.0), 0.0));
			if (abs(m) < half_ && y > 0.0 && y < 1.75) col = (y > 1.45 ? vec3(0.62, 0.58, 0.52) : y > 0.80 ? cloth : cloth.bgr * 0.5) * (1.1 - 2.2 * abs(m));
			if (f.y < 0.25) col = wall * 0.8;
		} else if (r2 > 0.62) {
			if (f.y < 0.80 && abs(m) < 0.60) col = f.y > 0.75 ? vec3(0.60, 0.42, 0.26) : vec3(0.20, 0.14, 0.09);
			else if (f.y < 0.80 + 0.35 * dice(vec2(floor(m * 7.0), n_ + id.x)) && abs(m) < 0.52) col = mix(cloth, vec3(0.55, 0.62, 0.30), dice(vec2(floor(m * 7.0), n_)));
		}
	}
	return col * vec3(1.0, 0.90, 0.76);
}
// a lit window from afar: two in five, each as bright as its owner likes it
float home(vec2 a) {
	float r = dice(a);
	return step(0.60, r) * (0.30 + 1.15 * fract(r * 57.0));
}
void fragment() {
	float wood = 0.0;
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	float dist = distance(wp, CAMERA_POSITION_WORLD);
	vec3 n = normalize(wn);
	vec3 tx = normalize(vec3(n.z, 0.0, -n.x) + vec3(1e-5, 0.0, 0.0));
	if (abs(n.y) > 0.95) tx = vec3(1.0, 0.0, 0.0);
	vec3 ty = cross(n, tx);
	vec3 e = vec3(dot(look, tx), dot(look, ty), dot(look, n));    // the look in the wall's frame
	vec3 s = vec3(dot(to_sun, tx), dot(to_sun, ty), dot(to_sun, n));
	vec2 p = UV;
	vec2 w = max(fwidth(UV), vec2(1e-4));
	float far = smoothstep(0.35, 1.25, max(w.x, w.y));
	float grime = texture(noise, wp.xz * 0.013 + wp.y * 0.021).r - 0.5;
	float fine = texture(noise, vec2(p.x * 0.11 + seed, p.y * 0.035)).g - 0.5;
	vec3 tint = COLOR.rgb;
	float open = COLOR.a;
	float seen_sun = s.z > 0.0 ? sun_seen(wp, n, CAMERA_POSITION_WORLD) : 0.0;
	vec3 base = vec3(0.585, 0.572, 0.545) * tint;
	float glass = 0.0;            // how much of it is glass
	float shine = 0.0;            // how polished the rest is
	float glass_sun = 1.0;
	vec3 gtint = vec3(1.0);
	vec3 inside = vec3(0.03);
	vec3 glow = vec3(0.0);
	vec2 pane = floor(p / vec2(1.5, 3.9));
	float rough = 0.012;
	float flood = 0.0;            // lamps that shine up a wall at night
	float lit;
	float self = 1.0;
	float mirror = 0.16;          // how much the glass shows of what is across the way
	float dark = 1.0;             // what one sees of the rooms by day
	bool tower = kind == 4.0 || kind == 16.0 || kind == 24.0;
	vec3 second = vec3(0.585, 0.572, 0.545) * ACC[int(clamp(seed * 16.0, 0.0, 15.0))];      // the house's second colour
	float luck = fract(seed * 16.0);
	if (kind == 1.0 || tower || kind == 13.0) {
		float fl = kind == 4.0 ? 4.0 : kind == 24.0 ? 3.15 : 3.9;
		if (kind == 24.0) base = second;
		float bay = kind == 4.0 ? 1.35 : 1.5;
		float up = mod(p.y, fl);
		float th = kind == 4.0 ? 0.15 : kind == 24.0 ? 0.24 : kind == 16.0 ? 0.22 : 0.50;
		float band = clamp((up - (fl - th)) / w.y + 0.5, 0.0, 1.0) + clamp((0.05 - up) / w.y + 0.5, 0.0, 1.0);
		if (kind == 16.0) {      // fins of glass on the upper floors, more of them the higher one looks
			float slim = bar(mod(p.x, 3.0) - 1.5, 0.06, w.x);
			band = max(band, mix(slim, 0.05, far) * smoothstep(18.0, 40.0, p.y));
		}
		if (kind == 13.0) band = bar(mod(p.x + 6.0 * sin(p.y * 0.05), 3.2) - 1.6, 0.13, w.x);
		float mull = bar(mod(p.x + bay * 0.5, bay) - bay * 0.5, 0.035, w.x) + (kind == 4.0 ? bar(up - 0.95, 0.03, w.y) : bar(up - 1.0, 0.025, w.y));
		band = mix(clamp(band, 0.0, 1.0), kind == 13.0 ? 0.08 : (th + 0.05) / fl, far);
		mull = mix(clamp(mull, 0.0, 1.0), 0.06, far);
		if (kind == 24.0) mull = max(mull, mix(bar(mod(p.x + 2.25, 4.5) - 2.25, 0.07, w.x), 0.03, far));
		pane = vec2(floor((p.x + bay * 0.5) / bay), floor(p.y / fl) * 3.0 + step(1.0, up));
		glass = (1.0 - band) * (1.0 - mull * 0.9);
		base = mix(vec3(0.16, 0.17, 0.18), base, band);
		// in the shade of the white edge above
		if (kind == 1.0) glass_sun = clamp((fl - th - up - 1.2 * s.y / max(s.z, 0.05)) / 0.25 + 1.0, 0.0, 1.0);
		inside = far > 0.99 || kind == 13.0 ? vec3(0.05) * (sky_c + sun_c * 0.2) : room(vec2(mod(p.x, 4.5), up), vec2(4.5, fl - 0.2), e, vec2(floor(p.x / 4.5), floor(p.y / fl)), 5.0, lit);
		float apron = kind == 24.0 ? mix(clamp((0.95 - up) / w.y + 0.5, 0.0, 1.0), 0.3, far) : 0.0;
		if (kind == 24.0) inside = mix(inside, tint * vec3(0.10, 0.11, 0.12) * (sky_c + sun_c * 0.4), apron);
		if (kind == 4.0 && up < 0.92) inside = vec3(0.030, 0.036, 0.042) * (sky_c + sun_c * 0.3);
		glow = vec3(1.0, 0.72, 0.42) * 0.16 * night * home(vec2(floor(p.x / 4.5), floor(p.y / fl)) + seed * 71.0) * far;
		gtint = kind == 13.0 ? vec3(0.42, 0.62, 1.20) : kind == 24.0 ? tint : tower ? vec3(0.40, 0.54, 0.76) : vec3(0.70, 0.84, 0.98);
		if (kind == 4.0 || kind == 16.0) gtint = seed < 0.34 ? vec3(0.36, 0.56, 0.88) : seed < 0.60 ? vec3(0.34, 0.62, 0.66) : seed < 0.80 ? vec3(0.46, 0.52, 0.64) : vec3(0.78, 0.58, 0.42);
		mirror = kind == 24.0 ? 0.36 - 0.10 * apron : tower ? 0.42 : kind == 13.0 ? 0.40 : 0.30;
		// a blind let down here and there, a floor that is darker than the next: nobody furnishes two alike
		float r3 = dice(pane * 1.3 + seed * 19.0);
		float down = step(0.80, r3) * step(0.4, dice(vec2(floor(p.y / fl), seed * 7.0)));
		float drop_ = smoothstep(-w.y, w.y, up - (fl - th) * (0.25 + 0.6 * fract(r3 * 37.0)));
		inside = mix(inside, vec3(0.34, 0.33, 0.31) * (sky_c * 0.5 + sun_c * 0.10), down * mix(drop_, 0.5, far) * (1.0 - night * 0.7) * (kind == 13.0 ? 0.0 : 0.8));
		dark = mix(tower ? 0.55 : 0.75, 1.0, night) * (1.0 + 0.5 * (dice(vec2(floor(p.y / fl), floor(p.x / 13.5) + seed * 5.0)) - 0.5) * (1.0 - far * 0.7));
	} else if (kind == 2.0 || kind == 3.0 || kind == 21.0 || kind == 22.0 || kind == 23.0) {
		// windows that stand back in the wall: c the field of one, h half of its opening, set how deep the glass lies
		vec2 c = kind == 3.0 ? vec2(3.6, 3.8) : kind == 21.0 ? vec2(3.2, 3.15) : kind == 22.0 ? vec2(1.45, 3.15) : kind == 23.0 ? vec2(2.9, 6.3) : vec2(2.9, 3.15);
		vec2 h = kind == 3.0 ? vec2(1.66, 1.18) : kind == 21.0 ? vec2(0.86, 1.20) : kind == 22.0 ? vec2(0.70, 0.98) : kind == 23.0 ? vec2(1.20, 2.78) : vec2(1.12, 1.12);
		float set = kind == 3.0 || kind == 22.0 ? 0.20 : kind == 21.0 ? 0.30 : kind == 23.0 ? 0.55 : 0.42;
		vec2 id = floor(p / c);
		vec2 q = mod(p, c) - vec2(c.x * 0.5, c.y * 0.5 - 0.05);
		vec2 in_ = q + e.xy / max(-e.z, 0.12) * set;
		vec2 m = (h - abs(q)) / w;
		float hole = clamp(m.x + 0.5, 0.0, 1.0) * clamp(m.y + 0.5, 0.0, 1.0);
		vec2 m2 = (h - abs(in_)) / w;
		float back = clamp(m2.x + 0.5, 0.0, 1.0) * clamp(m2.y + 0.5, 0.0, 1.0);
		vec2 up = in_ + s.xy / max(s.z, 0.08) * set;
		glass_sun = step(abs(up.x), h.x) * step(abs(up.y), h.y);
		float leaf = max(bar(in_.x - (kind == 21.0 || kind == 23.0 ? 0.0 : 0.28), 0.035, w.x), max(bar(abs(in_.x) - h.x, 0.05, w.x), bar(abs(in_.y) - h.y, 0.05, w.y)));
		if (kind == 22.0) leaf = max(bar(abs(in_.x) - h.x, 0.04, w.x), bar(abs(in_.y) - h.y, 0.05, w.y));
		float full = h.x * h.y * 4.0 / (c.x * c.y);
		glass = mix(hole * back * (1.0 - leaf), full * 0.86, far);
		base = kind == 3.0 ? vec3(0.082, 0.085, 0.092) : base * 1.02;
		vec3 plain = base;
		vec3 frame = vec3(0.09);
		if (kind == 21.0) {
			// brick: courses 7.5 cm high, every stone a shade of its own; a pale band at the floors, a sill under the window
			vec2 k = vec2(p.x + 0.13 * mod(floor(p.y / 0.077), 2.0), p.y) / vec2(0.26, 0.077);
			vec2 kw = w / vec2(0.26, 0.077);
			float near_ = smoothstep(0.9, 0.25, kw.y);
			float joint = max(bar(fract(k.x) - 0.5, 0.5, kw.x) * 0.0 + (1.0 - clamp((0.5 - abs(fract(k.x) - 0.5) - 0.025) / kw.x + 0.5, 0.0, 1.0)), 1.0 - clamp((0.5 - abs(fract(k.y) - 0.5) - 0.07) / kw.y + 0.5, 0.0, 1.0));
			base *= 1.0 + (0.52 * dice(floor(k)) - 0.26) * near_ + 0.18 * fine;
			base = mix(base, vec3(0.34, 0.32, 0.29), joint * near_ * 0.55);
			float stone = max(bar(q.y + c.y * 0.5 - 0.06, 0.13, w.y), bar(q.y + h.y + 0.07, 0.07, w.y) * bar(q.x, h.x + 0.12, w.x));
			base = mix(base, second, mix(stone, 0.10, far));
			frame = vec3(0.060, 0.045, 0.035);
		} else if (kind == 22.0) {
			// ribbons: a panel of the second colour instead of glass here and there, set over from floor to floor
			float pan = step(dice(vec2(floor((id.x + id.y * 1.0) / 2.0), id.y) + luck * 53.0), 0.34);
			float ribs = 1.0 - 0.34 * bar(mod(p.x, 0.145) - 0.0725, 0.012, w.x) * smoothstep(0.10, 0.03, w.x);
			vec3 panel = second * ribs * (0.90 + 0.20 * dice(id + 3.0)) * (1.0 + 0.25 * fine);
			glass *= 1.0 - mix(pan, 0.34, far);
			float rib = clamp(m.y + 0.5, 0.0, 1.0);
			base = mix(base, panel, mix(pan * rib, full * 0.34, far));
			hole *= 1.0 - pan;
			float gap = bar(mod(p.x, 2.9) - 1.45, 0.010, w.x) * (1.0 - rib);
			base *= 1.0 - 0.4 * gap;
		} else if (kind == 23.0) {
			// two storeys share a frame; between their windows a panel of the second colour
			float mid = bar(in_.y, 0.42, w.y);
			glass *= 1.0 - mix(mid, 0.15, far);
			base = mix(base, second, mix(hole * back * mid, full * 0.15, far));
			frame = mix(frame, second, mid);
			base *= 1.0 - 0.30 * bar(mod(p.y, 6.3) - 0.03, 0.02, w.y) * (1.0 - hole);
		} else if (kind == 2.0) {
			// the second colour: a field beside every other window, or whole strips of the front, or bands under the windows
			float side = clamp((abs(q.x) - h.x) / w.x + 0.5, 0.0, 1.0) * clamp(m.y + 0.5, 0.0, 1.0);
			float strip = step(0.72, dice(vec2(floor(id.x / 2.0), 7.0) + seed));
			float under = bar(q.y + h.y + 0.24, 0.24, w.y) * bar(q.x, h.x, w.x);
			float part = luck < 0.4 ? mix(side * step(0.5, fract((id.x + id.y) * 0.5)), 0.10, far) : luck < 0.75 ? strip : mix(under, 0.12, far);
			base = mix(base, second, part);
			plain = mix(plain, second, strip * step(0.4, luck) * step(luck, 0.75));
		} else {
			base = mix(base, second * 0.8, mix(bar(q.x - c.x * 0.5, 0.10, w.x) + bar(q.x + c.x * 0.5, 0.10, w.x), 0.055, far) * step(0.5, seed * 16.0 - 6.5));
		}
		vec3 reveal = plain * 0.62;
		base = mix(base, kind == 23.0 ? mix(reveal, base, back) : reveal, hole * (1.0 - far) * (1.0 - back * (kind == 23.0 ? 1.0 : 0.0)));
		base = mix(base, frame, hole * back * leaf * (1.0 - far));
		self = mix(1.0, 0.35, hole * (1.0 - back) * (1.0 - far));
		pane = id * 2.0 + vec2(step(0.28, in_.x), kind == 23.0 ? step(0.0, in_.y) : 0.0);
		vec2 rq = in_ + h;
		vec2 rh = h * 2.0;
		vec2 rid = id;
		if (kind == 23.0) { rh.y = 2.4; rid.y = id.y * 2.0 + step(0.0, in_.y); rq.y = in_.y > 0.0 ? in_.y - 0.38 : in_.y + 2.78; }
		if (kind == 22.0) { rh.x = 2.9; rq.x = mod(p.x + (in_.x - q.x), 2.9); rid.x = floor(p.x / 2.9); }
		inside = far > 0.99 ? vec3(0.045) * (sky_c + sun_c * 0.2) : room(rq, rh, e, rid, 4.2, lit);
		glow = vec3(1.0, 0.70, 0.40) * 0.17 * night * step(0.48, dice(id + seed * 71.0)) * far;
		mirror = kind == 3.0 ? 0.34 : kind == 22.0 || kind == 23.0 ? 0.26 : 0.20;
		gtint = kind == 3.0 ? vec3(0.66, 0.78, 0.95) : vec3(0.78, 0.88, 0.98);
		dark = mix(kind == 3.0 ? 0.6 : 0.9, 1.0, night);
	} else if (kind == 5.0) {
		// a net of gold-brown aluminium before blue glass
		vec2 a = vec2(p.x / 2.6 + p.y / 5.2, p.x / 2.6 - p.y / 5.2);
		vec2 wa = max(fwidth(a), vec2(1e-4));
		float net = max(bar(fract(a.x) - 0.5, 0.15, wa.x), bar(fract(a.y) - 0.5, 0.15, wa.y));
		net = max(net, max(bar(mod(p.y, 1.0) - 0.5, 0.10, w.y), bar(mod(p.x, 1.3) - 0.65, 0.05, w.x)));
		net = mix(net, 0.70, smoothstep(0.3, 0.9, max(max(wa.x, wa.y), w.y * 0.5)));
		glass = 1.0 - net;
		base = vec3(0.60, 0.275, 0.040) * tint * (1.0 + 0.5 * fine) * (0.93 + 0.14 * dice(floor(vec2(p.x / 5.2, p.y / 8.0))));
		shine = 0.42;
		mirror = 0.34;
		inside = vec3(0.02, 0.035, 0.05) * (sky_c + sun_c * 0.2);
		glow = vec3(1.0, 0.60, 0.22) * 0.20 * night * home(floor(vec2(p.x / 5.0, p.y / 4.0)));
		flood = night * (0.42 + 1.5 * exp(-p.y / 34.0) + 0.75 * smoothstep(95.0, 170.0, p.y));
		gtint = vec3(0.55, 0.78, 1.05);
		pane = floor(a);
	} else if (kind == 6.0) {
		float up = mod(p.y, 4.2);
		float fin = mix(bar(mod(p.x, 1.9) - 0.95, 0.30, w.x), 0.34, far);
		float slab = mix(clamp((up - 3.55) / w.y + 0.5, 0.0, 1.0), 0.15, far);
		glass = (1.0 - fin) * (1.0 - slab);
		base = mix(vec3(0.16, 0.175, 0.20), vec3(0.50, 0.52, 0.55), fin);
		shine = 0.45;
		mirror = 0.38;
		dark = mix(0.6, 1.0, night);
		inside = room(vec2(mod(p.x, 5.7), up), vec2(5.7, 3.6), e, floor(p / vec2(5.7, 4.2)), 5.0, lit);
		glow = vec3(1.0, 0.72, 0.42) * 0.15 * night * home(floor(p / vec2(5.7, 4.2)) + seed * 71.0) * far;
		gtint = vec3(0.64, 0.78, 0.98);
		pane = floor(p / vec2(1.9, 4.2));
	} else if (kind == 7.0) {
		base = vec3(0.43, 0.43, 0.42) * (1.0 + 0.5 * grime) * (1.0 - 0.18 * max(bar(mod(p.x, 6.0) - 3.0, 0.05, w.x), bar(mod(p.y, 6.0) - 3.0, 0.05, w.y)));
	} else if (kind == 8.0) {
		// a loggia let in two floors high: warm wood, plants, lamps
		vec3 r_ = room(vec2(mod(p.x, 8.0), p.y), vec2(8.0, 7.8), e, vec2(3.0, floor(seed * 91.0)), 3.4, lit);
		float plant = smoothstep(0.35, 0.6, texture(noise, vec2(p.x * 0.35 + seed, p.y * 0.30)).r + 0.32 - p.y * 0.17);
		base = mix(mix(vec3(0.072, 0.080, 0.098), vec3(0.32, 0.165, 0.075), night), vec3(0.05, 0.09, 0.03), plant);
		glow = vec3(1.0, 0.50, 0.17) * (0.015 + 0.80 * night) * (1.0 - plant) * (0.45 + 0.55 * smoothstep(0.0, 7.0, p.y));
		base = mix(base, r_ * 0.4 + base * 0.5, 0.3);
		self = 0.55;
	} else if (kind == 9.0) {
		// tall panes between posts of stone, a floor of 5.2 m, a band above them in the house's own colour
		float up = mod(p.y, 5.2);
		float post = mix(bar(mod(p.x, 6.0) - 3.0, 0.26, w.x), 0.09, far);
		float beam = mix(clamp((up - 3.55) / w.y + 0.5, 0.0, 1.0), 0.30, far);
		float foot_ = mix(clamp((0.16 - up) / w.y + 0.5, 0.0, 1.0), 0.03, far);
		float mull = mix(max(bar(mod(p.x, 1.5) - 0.75, 0.03, w.x), bar(up - 2.75, 0.03, w.y)), 0.05, far);
		glass = (1.0 - max(max(post, beam), foot_)) * (1.0 - mull);
		vec3 stone = vec3(0.50, 0.48, 0.44) * (1.0 - 0.25 * max(bar(mod(p.y, 0.9) - 0.45, 0.008, w.y), 0.0));
		base = mix(vec3(0.055), mix(stone, base, beam * (1.0 - post)), max(max(post, beam), foot_));
		base *= 1.0 - 0.35 * bar(up - 3.60, 0.035, w.y);
		vec2 id = floor(vec2(p.x + 3.0, p.y) / vec2(6.0, 5.2));
		vec2 q = vec2(mod(p.x + 3.0, 6.0), up);
		vec3 in_ = far > 0.99 ? vec3(0.26, 0.22, 0.17) : mix(shop(q, vec2(6.0, 3.6), e, id, smoothstep(0.01, 0.05, w.x)), vec3(0.26, 0.22, 0.17), far);
		inside = in_ * (0.34 * (sky_c.g / 0.27) * (1.0 - night) + 0.05 + 0.62 * night * step(0.18, dice(id + seed)));
		glass_sun = clamp((3.6 - up - 1.3 * s.y / max(s.z, 0.05)) / 0.25 + 1.0, 0.0, 1.0) * 0.6;
		mirror = 0.06;
		pane = vec2(floor(p.x / 1.5), id.y * 2.0 + step(2.75, up));
	} else if (kind == 10.0) {
		// poured rubber: even, a little worn where people walk, a pale line along both edges, a joint now and then
		vec2 g = wp.xz;
		float worn = texture(noise, g * 0.021).r - 0.5;
		float grain = texture(noise, g * 0.9).b - 0.5;
		float spot = smoothstep(0.66, 0.74, texture(noise, g * 0.17).g);
		base = tint * vec3(0.64, 0.40, 0.40) * (1.0 + 0.45 * worn + 0.20 * grain) * (1.0 - 0.16 * spot);
		float edge = bar(p.x - 0.42, 0.06, w.x);
		base = mix(base, vec3(0.50, 0.47, 0.42), edge * 0.8 * step(0.5, abs(n.y)));
	} else if (kind == 11.0) {
		vec2 a = vec2(p.x / 3.4 + p.y / 2.6, p.x / 3.4 - p.y / 2.6);
		vec2 wa = max(fwidth(a), vec2(1e-4));
		vec2 f = fract(a);
		float d = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float seam = mix(1.0 - clamp((d - 0.045) / max(wa.x, wa.y) + 0.5, 0.0, 1.0), 0.18, smoothstep(0.2, 0.6, max(wa.x, wa.y)));
		base = vec3(0.60, 0.61, 0.62) * tint * mix(0.86 + 0.24 * dice(floor(a)), 0.98, far) * (1.0 - 0.62 * seam);
		vec3 t2 = tx * (f.x + f.y - 1.0) + ty * (f.x - f.y);
		n = normalize(n + t2 * 0.13 * (1.0 - far));
		shine = 0.16;
		rough = 0.06;
	} else if (kind == 17.0) {
		// a clipped hedge: small leaves, dark between them, young ones on top
		vec2 g = abs(n.y) > 0.5 ? wp.xz : p;
		float l1 = texture(noise, g * 0.62).b;
		float l2 = texture(noise, g * 1.9 + 0.3).g;
		float leaf = clamp((l1 * 0.6 + l2 * 0.5 - 0.42) * 3.2, 0.0, 1.0);
		base = mix(vec3(0.034, 0.060, 0.018), mix(vec3(0.100, 0.180, 0.045), vec3(0.155, 0.235, 0.055), dice(floor(g * 7.0))), leaf) * tint * (1.0 + 0.5 * grime);
		open = max(open, 0.55);
		n = normalize(n + (tx * (l1 - 0.5) + ty * (l2 - 0.5)) * 1.1 * (1.0 - far));
		self = mix(0.45, 1.0, smoothstep(0.0, 0.7, p.y));
	} else if (kind == 25.0) {
		// the glass of a street lamp
		base = vec3(0.62);
		glow = vec3(1.0, 0.80, 0.52) * 2.6 * night;
	} else if (kind == 18.0) {
		// petals of deep blue glass on fine white ribs
		float clear_ = 1.0 - step(0.9, tint.r);              // the round roof over the avenue is of clear glass
		vec2 cell = mix(vec2(2.4, 1.6), vec2(4.2), clear_);
		float rib = mix(max(bar(mod(p.x, cell.x) - cell.x * 0.5, 0.028, w.x), bar(mod(p.y, cell.y) - cell.y * 0.5, 0.022, w.y)), 0.03, smoothstep(0.10, 0.45, max(w.x, w.y)));
		glass = 1.0 - rib;
		base = mix(vec3(0.34, 0.38, 0.46), vec3(0.58), clear_);
		float deep_ = 0.6 + 0.8 * texture(noise, wp.xz * 0.018 + seed).r;
		inside = mix(vec3(0.010, 0.026, 0.092) * deep_, vec3(0.150, 0.170, 0.178) * deep_, clear_) * (sky_c * 1.4 + sun_c * (0.30 + 0.55 * seen_sun)) + vec3(0.10, 0.22, 0.65) * 0.30 * night * (1.0 - clear_);
		gtint = mix(vec3(0.46, 0.62, 1.05), vec3(0.88, 0.95, 1.0), clear_);
		mirror = mix(0.30, 0.26, clear_);
		pane = floor(p / cell);
	} else if (kind == 19.0) {
		// white steel in triangles before the blue edge of the golden tower
		float fl = 8.0;
		vec2 q = vec2(mod(p.x, 6.0), mod(p.y, fl));
		float up_ = mod(floor(p.y / fl), 2.0) > 0.5 ? q.x / 6.0 : 1.0 - q.x / 6.0;
		float steel = max(max(bar(q.x - 0.12, 0.13, w.x), bar(q.y - 0.12, 0.13, w.y)), bar((q.y / fl - up_) * 4.8, 0.13, max(w.x, w.y)));
		steel = mix(steel, 0.13, smoothstep(0.6, 1.6, max(w.x, w.y)));
		glass = 1.0 - steel;
		base = vec3(0.66, 0.67, 0.68);
		inside = vec3(0.016, 0.030, 0.055) * (sky_c + sun_c * 0.3);
		glow = vec3(1.0, 0.72, 0.42) * 0.14 * night * home(floor(p / vec2(6.0, 4.0)));
		gtint = vec3(0.48, 0.68, 1.02);
		mirror = 0.40;
		pane = floor(p / vec2(1.5, 4.0));
	} else if (kind == 20.0) {
		float k = floor(seed * 32.0);
		vec3 t = dec(texture(names, vec2((mod(k, 2.0) + p.x) * 0.5, (floor(k * 0.5) + 1.0 - p.y) / 16.0)).rgb);
		base = t * 0.72;
		glow = t * (0.03 + 1.05 * night);
	} else if (kind == 12.0) {
		base = vec3(0.50, 0.495, 0.48) * tint * (1.0 + 0.5 * grime + 0.3 * fine) * (1.0 - 0.2 * bar(mod(p.x, 7.5) - 3.75, 0.02, w.x));
	} else if (kind == 14.0) {
		if (tint.b > tint.r * 1.05 && abs(n.y) < 0.5) {
			// a rail: posts and a hand rail, light between
			float top_ = clamp((p.y - 1.0) / w.y + 0.5, 0.0, 1.0);
			float post = w.x > 0.35 ? 0.0 : bar(mod(p.x, 1.6) - 0.8, 0.03, w.x);
			if (max(top_, post) < 0.5 && dist < 220.0) { if (fract(p.y * 7.0) > 0.11 || w.y > 0.05) discard; }
			wood = top_;
		}
		base = vec3(0.42, 0.44, 0.46) * tint;
		shine = 0.35;
		if (wood > 0.5) {
			// the hand rail: an oiled larch board, its grain along it, a butt joint every three metres
			float g = texture(noise, vec2(p.x * 0.11 + seed, p.y * 1.9)).r * 0.6 + texture(noise, vec2(p.x * 0.9, p.y * 5.3)).g * 0.4;
			base = mix(vec3(0.185, 0.090, 0.040), vec3(0.42, 0.235, 0.115), smoothstep(0.30, 0.70, g)) * (1.0 - 0.6 * bar(mod(p.x, 3.2) - 1.6, 0.006, w.x));
			shine = 0.05;
		}
	} else if (kind == 15.0) {
		float win = bar(p.y - 2.05, 0.62, w.y) * (1.0 - bar(mod(p.x, 2.9), 0.16, w.x));
		glass = win;
		base = mix(vec3(0.62, 0.63, 0.64), vec3(0.06, 0.20, 0.44), bar(p.y - 0.95, 0.16, w.y));
		inside = vec3(0.10, 0.10, 0.09) * (sky_c + sun_c * 0.2) + vec3(1.0, 0.9, 0.7) * 0.4 * night;
		shine = 0.12;
	} else {
		float joint = kind == 0.0 ? max(bar(mod(p.x, 3.0) - 1.5, 0.012, w.x), bar(mod(p.y, 1.5) - 0.75, 0.012, w.y)) : 0.0;
		base *= 1.0 + 0.30 * grime * (0.5 + 0.5 * step(abs(n.y), 0.5)) + 0.22 * fine;
		base *= 1.0 - 0.30 * joint * (1.0 - far) * step(1.6, p.y + 10.0 * step(0.5, abs(n.y)));
	}
	// what years of rain and dust leave: streaks under every edge, a grey foot, patches of another shade
	if (abs(n.y) < 0.4 && (kind < 4.0 || kind == 9.0 || kind == 12.0 || (kind > 20.5 && kind < 23.5))) {
		float run = texture(noise, vec2(p.x * 0.23 + seed * 3.0, p.y * 0.012)).g;
		float run2 = texture(noise, vec2(p.x * 0.9, p.y * 0.03 + seed)).b;
		base *= 1.0 - (0.26 * smoothstep(0.46, 0.80, run) + 0.14 * smoothstep(0.5, 0.8, run2) * (1.0 - far)) * (kind == 3.0 ? 0.4 : 1.0);
		base *= mix(vec3(1.0), vec3(1.02, 0.985, 0.93), clamp(0.5 + 1.4 * grime, 0.0, 1.0));
	}
	float foot = (kind < 10.0 || kind > 20.5) && abs(n.y) < 0.4 ? 1.0 - 0.20 * exp(-p.y * 0.8) : 1.0;
	float lam = max(dot(n, to_sun), 0.0) * seen_sun;
	float sky = open * (0.62 + 0.38 * n.y);
	vec3 from_low = vec3(0.30, 0.31, 0.24) * (sun_c * 0.42 + sky_c * 0.5) * (0.5 - 0.5 * n.y) * (0.35 + 0.65 * open);
	vec3 light = sun_c * lam / to_sun.y * 0.86 + sky_c * sky * 1.05 + from_low + lamp_c * 0.10 * exp(-max(wp.y + 60.0, 0.0) / 9.0);
	vec3 col = base * (light * self * foot + vec3(1.0, 0.80, 0.52) * flood);
	if (shine > 0.0) {
		vec3 r = reflect(look, n);
		float f = shine + (1.0 - shine) * pow(1.0 - abs(e.z), 5.0) * 0.6;
		vec3 m = around(r, seed) * (0.35 + 0.65 * open) + sun_c * pow(max(dot(r, to_sun), 0.0), 40.0) * 1.6 * seen_sun;
		col = mix(col, m * mix(vec3(1.0), base * (kind == 5.0 ? 2.3 : 1.7), kind == 5.0 ? 1.0 : shine > 0.3 ? 0.85 : 0.0), f * (1.0 - glass));
	}
	if (glass > 0.003) {
		// no two panes hang quite alike: the picture in them breaks from one to the next
		vec2 j = vec2(dice(pane + seed * 31.0), dice(pane + seed * 47.0 + 9.0)) - 0.5;
		j = mix(j, vec2(0.0), smoothstep(0.10, 0.42, max(w.x, w.y)));
		float sway = texture(noise, p * 0.021 + seed).r - 0.5;
		float sway2 = texture(noise, p * 0.05 - seed).g - 0.5;
		vec3 gn = normalize(n + (tx * j.x + ty * j.y) * rough * 2.6 + (tx * sway + ty * sway2 * 0.5) * 0.020);
		vec3 r = reflect(look, gn);
		float f = 0.10 + 0.90 * pow(1.0 - max(dot(-look, gn), 0.0), 5.0);
		f = clamp(f * 1.3 + mirror * (1.0 + 0.28 * (dice(pane + 3.0) - 0.5) * smoothstep(0.5, 0.12, max(w.x, w.y))), 0.0, 1.0);
		// a tall pane shows the sky from well above the roofs across the way, and the darker for it
		vec3 m = around(normalize(r + vec3(0.0, 0.05 + 0.16 * smoothstep(6.0, 60.0, p.y), 0.0)), seed) * gtint * (0.40 + 0.60 * open);
		if (kind == 24.0) m = mix(m, sky_of(vec3(r.x, abs(r.y) + 0.12, r.z)) * gtint * 1.15, 0.55);
		m += sun_c * smoothstep(0.99955, 0.99992, dot(r, to_sun)) * 9.0 * seen_sun + sun_c * pow(max(dot(r, to_sun), 0.0), 260.0) * 1.2 * seen_sun;
		vec3 g = inside * dark * (1.0 + 0.5 * lam * glass_sun) * mix(vec3(1.0), gtint, 0.4) + glow;
		col = mix(col, mix(g, m, f), glass);
	} else {
		col += glow;
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
