shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
// The ground of the rest of the city (Quarters). UV2.y what it is: 0 asphalt, 1 pavement, 2 the strip before the walls of a small
// street, 3 yards, 4 grass and fields, 5 water, 6 ballast, 7 a kerb's face, 8 paint, 9 a kerb's top, 10 and 11 rails, 12 the street beside a kerb (UV.y: metres from it). UV: along and up (7 and more).
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
#include "res://shaders/sam_quarter.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 nw;
varying vec4 haze;
varying flat float code;
vec3 pic(int l, vec2 uv) { return dec(texture(tex, vec3(uv, float(l))).rgb); }
float grey(vec3 c) { return dot(c, vec3(0.30, 0.59, 0.11)); }
void vertex() {
	code = UV2.y;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD);
	if (code > 7.5) {
		// paint and rails lie on the street: drawn a little nearer to the eye than they are
		vec3 to = CAMERA_POSITION_WORLD - wp;
		float d = length(to);
		VERTEX += to / d * min(0.004 * d, 0.5);
	}
}
void fragment() {
	int l = int(code + 0.5);
	vec2 g = wp.xz;
	vec3 look = CAMERA_POSITION_WORLD - wp;
	float d = length(look);
	look /= d;
	float v = texture(noise, g * 0.0083).r;
	float v2 = texture(noise, g.yx * 0.093).r;
	float v3 = texture(noise, g * 0.031 + 0.21).r;
	vec3 li = texture(light_map, (g - area.xy) / area.zw).rgb;
	vec2 so = texture(soft_map, (g - area.xy) / area.zw).rg;
	vec3 base;
	float gloss = 0.0;
	float micro = 1.0;
	if (l == 0 || l == 12) {
		vec4 t = texture(tex, vec3(g / 3.0, 0.0));
		base = dec(t.rgb);
		micro = mix(1.0, t.a * 2.0, clamp(1.3 - d / 60.0, 0.0, 1.0));
		// old asphalt: paler where the wheels run, patched with darker squares, dust drifted in from the edges
		base = mix(base, vec3(grey(base)) * vec3(0.90, 0.99, 1.13), 0.85) * 0.84;
		base *= (0.90 + 0.22 * v) * (0.90 + 0.20 * v2);
		base = mix(base, vec3(0.135, 0.120, 0.098), smoothstep(0.50, 0.72, v3 * 0.7 + v2 * 0.3) * 0.40);
		gloss = 0.035;
		if (l == 12) {
			// a drift of pale dust against the kerb, now wide, now gone, dark in the very corner, dry leaves here and there
			float wide = texture(noise, g * 0.037 + 0.3).r;
			float f = texture(noise, g * 2.7).r;
			float n_ = texture(noise, g * 0.47).b;
			float near_ = clamp(1.0 - UV.y / min(0.16 + 1.05 * smoothstep(0.25, 0.80, wide), 0.95), 0.0, 1.0);
			float dust = smoothstep(0.0, 0.75, near_ * (0.55 + 0.9 * f)) * (0.35 + 0.60 * smoothstep(0.2, 0.7, n_));
			vec3 sand = vec3(0.262, 0.232, 0.184) * (0.72 + 0.40 * n_) * (0.86 + 0.28 * f);
			float leaf = smoothstep(0.69, 0.73, texture(noise, g.yx * 2.1 + 0.4).g) * step(UV.y, 0.55) * step(0.38, wide) * 0.85;
			sand = mix(sand, mix(vec3(0.20, 0.115, 0.030), vec3(0.105, 0.060, 0.028), n_), leaf);
			float in_ = 1.0 - smoothstep(0.010, 0.045, UV.y);
			base = mix(base, sand * (1.0 - 0.55 * in_), max(max(dust, leaf), in_ * 0.75));
		}
	} else if (l == 1) {
		vec4 t = texture(tex, vec3(g / 2.2, 4.0));
		base = dec(t.rgb) * (0.80 + 0.30 * v) * (0.88 + 0.20 * v2);
		micro = mix(1.0, t.a * 2.0, clamp(1.3 - d / 60.0, 0.0, 1.0));
	} else if (l == 2) {
		// before the walls: concrete here, trodden earth there
		vec3 c = pic(9, g / 2.0);
		c = mix(c, vec3(grey(c)), 0.35) * (0.62 + 0.30 * v2) * vec3(1.0, 0.985, 0.95);
		vec3 e = pic(5, g / 2.6) * vec3(1.02, 0.99, 0.94) * (0.80 + 0.3 * v2);
		base = mix(c, e, smoothstep(0.44, 0.52, v * 0.5 + v3 * 0.5));
	} else if (l == 3 || l == 4) {
		vec3 soil = pic(8, g / 3.0) * vec3(0.96, 0.97, 1.0);
		vec3 grit = pic(5, g / 2.16) * vec3(1.02, 0.99, 0.94);
		vec3 gr = pic(7, g / 2.9);
		gr = mix(gr, vec3(grey(gr)) * vec3(0.84, 1.02, 0.62), 0.74) * 0.72;
		float w = clamp(so.r * 1.5 - 0.25 + (v2 - 0.5) * 0.9 + (v3 - 0.5) * 0.5, 0.0, 1.0);
		if (l == 4) w = clamp(w + 0.22, 0.0, 1.0);
		base = mix(mix(soil, grit, smoothstep(0.40, 0.60, v3) * (l == 3 ? 0.75 : 0.25)), gr, smoothstep(0.25, 0.75, w) * 0.88);
		base *= (0.82 + 0.34 * v) * (0.90 + 0.20 * v2);
		if (l == 4) {
			// fields: strips ploughed this way or that
			vec2 q = floor(g / vec2(85.0, 140.0) + v * 0.0);
			float r = fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
			float row = r > 0.5 ? g.x : g.y;
			base *= 1.0 - 0.16 * (0.5 + 0.5 * sin(row * 6.2831853 / 0.9)) * (1.0 - smoothstep(0.15, 0.6, fwidth(row)));
			base *= 0.88 + 0.28 * r;
		}
	} else if (l == 5) {
		base = vec3(0.060, 0.078, 0.066);
		gloss = 0.6;
	} else if (l == 6) {
		base = pic(5, g / 1.7) * vec3(0.72, 0.70, 0.69);
	} else if (l == 7 || l == 9) {
		float w = fwidth(UV.x);
		float near = clamp(1.25 - w * 5.0, 0.0, 1.0);
		float j = abs(fract(UV.x + 0.5) - 0.5);
		float stone = fract(sin(floor(UV.x) * 12.9898 + floor(g.x * 0.05) * 3.1) * 43758.5453);
		base = pic(10, UV / 2.0 + stone);
		base = mix(base, vec3(grey(base)), 0.6) * vec3(0.72, 0.71, 0.68) * (0.84 + 0.32 * mix(0.5, stone, near));
		base *= 1.0 - 0.72 * near * (1.0 - smoothstep(0.006, 0.013 + w, j));
		if (l == 7) base = mix(vec3(0.200, 0.172, 0.132) * (0.8 + 0.4 * v2), base * 0.94, smoothstep(0.0, 0.10, UV.y - 0.05 - 0.07 * v2));
	} else if (l == 8) {
		base = vec3(0.60, 0.60, 0.57) * (0.62 + 0.55 * texture(noise, g * 0.47).b);
		base = mix(base, vec3(0.13), smoothstep(0.52, 0.64, texture(noise, g * 1.3).r) * 0.6);
	} else {
		base = l == 10 ? vec3(0.42, 0.40, 0.38) : vec3(0.13, 0.085, 0.06);
		gloss = l == 10 ? 0.3 : 0.0;
	}
	bool up = l != 7 && l != 11;
	float sun = smoothstep(0.16, 0.84, li.b);
	if (turned > 0.0) sun = mix(sun, up ? sun_on_ground(wp, CAMERA_POSITION_WORLD) : sun_in_air(wp, nw, CAMERA_POSITION_WORLD), turned);
	float a = corner(li.g);
	vec3 n = normalize(nw);
	sun *= max(dot(n, to_sun), 0.0) / to_sun.y;
	if (!up) a *= 0.72;
	vec3 cs = d < 140.0 ? car_shade(wp) : vec3(1.0, 1.0, 0.0);
	sun *= cs.x;
	a *= cs.y;
	if (wet > 0.0 && up) base *= mix(1.0, 0.60, wet);
	vec3 col = base * (sun_c * (sun * micro) + sky_c * a + thrown() * cs.y + lamp_c * (0.05 + so.g) + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps));
	if (up && (gloss > 0.0 || wet > 0.0)) {
		vec3 r = reflect(-look, n);
		float f = pow(1.0 - max(dot(look, n), 0.0), 5.0);
		if (l == 5) {
			vec2 rip = texture(noise, g * 0.35 + TIME * vec2(0.021, 0.013)).rg - 0.5;
			r = normalize(r + vec3(rip.x, 0.0, rip.y) * 0.12);
		}
		float k = l == 5 ? 0.08 + 0.92 * f : gloss * (0.3 + 2.0 * f) + wet * (0.04 + 0.60 * f);
		col = mix(col, sky_of(vec3(r.x, abs(r.y), r.z)) * (0.4 + 0.6 * a), clamp(k, 0.0, 0.95));
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
