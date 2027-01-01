shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The houses of the rest of the city (Quarters). UV: metres of the picture along the wall and up it, on a roof metres along the
// eave and up the slope; UV2: the house's own number, which picture (+ a quarter: this piece stands on the ground);
// COLOR: the paint its walls are washed with (half: as the picture has it), alpha: which colour its doors and gate have.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_quarter.gdshaderinc"
uniform sampler2DArray front : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray trim : filter_linear_mipmap, repeat_enable;      // red: no wall, green: doors and gates, blue: window frames
const vec2 SIZE[64] = vec2[64](vec2(4.5,3.4),vec2(4.5,3.9),vec2(4.5,3.9),vec2(4.5,3.9),vec2(4.5,3.4),vec2(4.5,3.9),vec2(4.5,3.9),vec2(4.5,3.4),vec2(9.0,3.4),vec2(9.0,3.9),vec2(9.0,3.9),vec2(9.0,9.0),vec2(9.0,4.2),vec2(9.0,4.4),vec2(9.0,10.0),vec2(9.0,9.0),vec2(8.0,3.6),vec2(8.0,3.6),vec2(8.0,3.6),vec2(8.0,3.6),vec2(6.0),vec2(6.0),vec2(6.0),vec2(6.0),vec2(6.0),vec2(6.0),vec2(9.0,3.9),vec2(9.0,9.0),vec2(8.0,5.0),vec2(13.2,8.4),vec2(9.0,3.8),vec2(9.0,4.2),vec2(8.0,3.6),vec2(8.0,3.1),vec2(8.0,3.6),vec2(8.0,3.1),vec2(8.0,3.6),vec2(9.0,4.6),vec2(9.0,4.6),vec2(9.0,9.0),vec2(9.0,1.5),vec2(9.0,1.4),vec2(9.0,7.2),vec2(9.0,3.3),vec2(9.0,3.9),vec2(9.0,3.6),vec2(9.0,4.3),vec2(9.0,6.2),vec2(13.2,9.0),vec2(9.0,7.2),vec2(4.0,3.3),vec2(13.2,5.6),vec2(13.2,5.6),vec2(9.0,4.8),vec2(9.0,2.8),vec2(9.0,6.2),vec2(4.2,3.3),vec2(4.2,3.3),vec2(4.2,3.4),vec2(8.0,3.6),vec2(8.0,3.6),vec2(8.0,3.1),vec2(8.0,2.6),vec2(8.0,2.6));
const vec3 DOORS[8] = vec3[8](vec3(0.50, 0.50, 0.50), vec3(0.34, 0.20, 0.12), vec3(0.22, 0.42, 0.28), vec3(0.24, 0.40, 0.60), vec3(0.50, 0.50, 0.50), vec3(0.42, 0.15, 0.12), vec3(0.62, 0.62, 0.60), vec3(0.50, 0.38, 0.26));
varying vec3 wp;
varying vec3 nw;
varying vec4 haze;
varying flat float code;
varying flat float seed;
float dice(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void vertex() {
	code = UV2.y;
	seed = UV2.x;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float d = length(to);
	vec3 look = to / d;
	vec3 n = normalize(nw);
	int l = int(code + 0.01);
	bool wall = l < 64;
	bool foot = fract(code + 0.01) > 0.2;
	vec2 at = abs(n.y) > 0.3 ? wp.xz : vec2(dot(wp.xz, vec2(n.z, -n.x)), wp.y);
	float big = texture(noise, at * 0.021 + seed).r;
	float mid = texture(noise, at * 0.093 + seed * 3.0).g;
	float fine = texture(noise, at * 0.61 + seed * 7.0).b;
	vec3 base;
	float glass = 0.0;
	float glow = 0.0;
	float shade = 1.0;
	if (wall) {
		vec2 uv = UV / SIZE[l];
		vec4 t = texture(front, vec3(uv.x, 1.0 - uv.y, float(l)));
		vec3 k = texture(trim, vec3(uv.x, 1.0 - uv.y, float(l))).rgb;
		base = dec(t.rgb);
		glass = t.a;
		float paint = (1.0 - clamp(k.r + k.g + k.b, 0.0, 1.0)) * (1.0 - glass);
		// the wash of every wall is its own, paler where the sun and the rain got at it
		vec3 wash = COLOR.rgb * 2.0;
		base *= mix(vec3(1.0), wash * (0.86 + 0.28 * big) * (0.91 + 0.18 * mid), paint);
		vec3 door = DOORS[int(COLOR.a * 7.99)] * 2.0;
		base *= mix(vec3(1.0), door * (0.9 + 0.2 * mid), k.g);
		base *= 1.0 - 0.10 * (fine - 0.5) * paint;
		// dust and splashed rain at the foot, streaks below the eaves
		float up = foot ? UV.y : 9.0;
		float low = 1.0 - smoothstep(0.05, 0.75, up + (mid - 0.5) * 0.5);
		base = mix(base, base * vec3(0.62, 0.56, 0.49), low * 0.55);
		float run = smoothstep(0.55, 0.85, texture(noise, vec2(at.x * 0.47, at.y * 0.035) + seed).b) * paint;
		base *= 1.0 - 0.14 * run;
		shade = mix(1.0, 0.70, 1.0 - smoothstep(-0.05, 0.9, up));
		float r = dice(vec2(floor(uv.x * 3.0) + seed * 91.0, floor(uv.y * 2.0) * 7.0 + seed * 53.0));
		glow = glass * step(0.55, fract(r * 17.0)) * (0.6 + 0.4 * fract(r * 5.0));
	} else {
		base = COLOR.rgb * (0.80 + 0.26 * big + 0.16 * mid);
		if (l == 64) {
			// waves of slate: ribs down the slope, a step where a sheet lies on the next, lichen and soot
			float w = fwidth(UV.x);
			base *= 1.0 - 0.24 * (0.5 + 0.5 * sin(UV.x * 6.2831853 / 0.15)) * (1.0 - smoothstep(0.05, 0.14, w));
			float s = fract(UV.y / 1.45 + 0.02);
			base *= 1.0 - 0.34 * smoothstep(0.965, 1.0, s) * (1.0 - smoothstep(0.05, 0.3, fwidth(UV.y)));
			base *= 1.0 - 0.16 * smoothstep(0.48, 0.52, abs(fract(UV.x / 1.1) - 0.5)) * (1.0 - smoothstep(0.02, 0.1, w));
			base = mix(base, base * vec3(0.78, 0.80, 0.66), smoothstep(0.52, 0.75, mid) * 0.5);
			base *= 1.0 - 0.30 * clamp(texture(noise, vec2(UV.x * 0.21 + seed, UV.y * 0.03)).b * 1.6 - 0.8, 0.0, 0.6);
		} else if (l == 65) {
			base = rusted(base, big);
			float w = fwidth(UV.x);
			float s = abs(fract(UV.x / 0.42) - 0.5);
			base *= 1.0 + (0.16 * smoothstep(0.40, 0.44, s) - 0.42 * smoothstep(0.455, 0.49, s)) * (1.0 - smoothstep(0.03, 0.16, w));
			base *= 1.0 - 0.20 * clamp(texture(noise, vec2(UV.x * 0.25 + seed, UV.y * 0.04)).b * 1.6 - 0.8, 0.0, 0.6);
		} else if (l == 66) {
			base *= 0.72 + 0.34 * texture(noise, wp.xz * 0.17 + seed).r;
		} else if (l == 67) {
			base *= 0.82;
		}
	}
	if (dot(n, look) > 0.0) n = -n;
	float sun = 0.0;
	float nl = max(dot(n, to_sun), 0.0) / to_sun.y;
	float y = wp.y - land(wp.xz);
	vec3 li = light_at(wp.xz + n.xz * 0.9);
	if (nl > 0.0) {
		// the sheet says up to what height this spot lies in the shade of what stands before it
		sun = n.y > 0.35 && !wall ? 1.0 : smoothstep(-0.35, 0.35, y - max(li.x - 0.3, 0.0));
		sun = day_air(sun, wp + n * 0.05, n, CAMERA_POSITION_WORLD);
	}
	float open = n.y > 0.35 ? 1.0 : mix(0.30 + 0.70 * li.y, 1.0, clamp(y / 9.0, 0.0, 1.0)) * (0.60 + 0.40 * n.y);
	if (!wall && l != 66 && !FRONT_FACING) {
		base = vec3(0.150, 0.112, 0.078) * (0.75 + 0.5 * mid);
		sun = 0.0;
		open = 0.35;
	}
	vec3 col = base * (sun_c * (sun * nl) + sky_c * (n.y > 0.35 ? vec3(1.0) : BOUNCE) * open + thrown() * 1.6 * (1.0 - abs(n.y)) + lamp_c * (0.05 + 0.75 * li.z) * (1.0 - n.y * n.y)) * shade;
	if (glass > 0.0) {
		vec3 rd = reflect(look, n);
		float f = 0.06 + 0.94 * pow(1.0 - abs(dot(look, n)), 5.0);
		float cloth = step(0.45, dice(vec2(floor(UV.x / 1.4) + seed * 71.0, floor(UV.y / 2.8) + seed * 13.0)));
		vec3 in_ = mix(vec3(0.040, 0.038, 0.034), vec3(0.34, 0.31, 0.26) * (0.75 + 0.25 * sin(UV.x * 40.0) * (1.0 - smoothstep(0.02, 0.08, fwidth(UV.x)))), cloth * 0.55);
		vec3 room = in_ * (sky_c * 1.3 * open + sun_c * sun * nl * 0.5) + sky_of(vec3(rd.x, abs(rd.y) * 0.6 + 0.06, rd.z)) * (f + 0.06);
		col = mix(col, room + vec3(1.0, 0.62, 0.27) * 0.60 * night * glow, glass);
	}
	if (wet > 0.0 && n.y > 0.35) col *= mix(1.0, 0.62, wet);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
