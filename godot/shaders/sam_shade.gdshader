shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// The shade that cars and people cast on Samarkand's ground, whose own light was worked out beforehand: one flat sheet
// under each of them, darker only where the sun and the sky really reach the place.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_sheets.gdshaderinc"
uniform vec4 bones[30];        // the hero's limbs as he stands now: both ends and how thick (CityShade)
varying vec3 wp;
varying vec2 q;
varying flat vec4 box;       // half width, half length, height; to 0.4 a car, from 0.6 a person, 2 the hero: the way between is how strong its shade is
varying flat vec2 lean;      // where the shade of a point one metre up falls
varying flat float pale;

void vertex() {
	box = INSTANCE_CUSTOM;
	vec3 d = transpose(mat3(MODEL_MATRIX)) * to_sun;
	lean = -d.xz / max(d.y, 0.2);
	vec2 reach = lean * box.z;
	vec2 lo = min(-box.xy, -box.xy + reach) - 0.55;
	vec2 hi = max(box.xy, box.xy + reach) + 0.55;
	q = mix(lo, hi, VERTEX.xz + 0.5);
	wp = (MODEL_MATRIX * vec4(q.x, 0.02, q.y, 1.0)).xyz;
	vec3 v = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	float l = length(v);
	pale = 1.0 - smoothstep(box.w > 0.5 ? 40.0 : 75.0, box.w > 0.5 ? 60.0 : 110.0, length((VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz));
	// a little nearer to the eye along the same line, so that it lies on kerbs and slopes
	POSITION = PROJECTION_MATRIX * vec4(v * (1.0 - min(0.16, l * 0.04) / l), 1.0);
	pale *= clamp(box.w > 0.5 ? (box.w - 0.6) * 2.5 : box.w * 2.5, 0.0, 1.0);
	if (pale <= 0.0) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}

float slab(vec2 at, vec2 dir, vec3 lo, vec3 hi, float soft) {      // how much of a box stands in the sun's way
	vec3 o = vec3(at.x, 0.0, at.y);
	vec3 d = vec3(-dir.x, 1.0, -dir.y);
	vec3 inv = 1.0 / (d + vec3(1e-4));
	vec3 a = min((lo - o) * inv, (hi - o) * inv), c = max((lo - o) * inv, (hi - o) * inv);
	float n = max(max(a.x, a.y), max(a.z, 0.0)), f = min(c.x, min(c.y, c.z));
	return smoothstep(0.0, soft + 0.06 * n, f - n);
}

float limb(vec2 p, vec2 a, vec2 b, float ra, float rb, float soft) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-5), 0.0, 1.0);
	return 1.0 - smoothstep(-soft, soft, distance(p, a + ab * t) - mix(ra, rb, t));
}

void fragment() {
	float shut = 0.0, dim = 1.0;
	if (box.w < 0.5) {
		vec2 e = max(abs(q) - box.xy, 0.0);
		float deep = clamp(min(box.x - abs(q.x), box.y - abs(q.y)) / 0.4, 0.0, 1.0);
		dim = 1.0 - exp(-dot(e, e) * 7.0) * (0.58 + 0.38 * deep);
		shut = slab(q, lean, vec3(-box.x, 0.17, -box.y), vec3(box.x, box.z * 0.62, box.y), 0.10);
		shut = max(shut, slab(q, lean, vec3(-box.x * 0.80, box.z * 0.5, -box.y * 0.62), vec3(box.x * 0.80, box.z, box.y * 0.38), 0.14));
	} else {
		// v156: looked at from the sun every part of the body is round, so its shade is drawn there
		float per = length(lean), k = sqrt(1.0 + per * per);
		vec2 way = lean / max(per, 1e-4);
		vec2 to = vec2(-way.y, way.x);
		vec2 at = vec2(dot(q, to), dot(q, way) / k);
		float s = 0.016 + 0.022 * clamp(dot(q, way) / max(per, 0.05), 0.0, 1.8);
		if (box.w > 1.5) {
			for (int i = 0; i < 15; i++) {
				vec4 m = bones[i * 2], n = bones[i * 2 + 1];
				shut = max(shut, limb(at, vec2(dot(m.xz, to), (dot(m.xz, way) + per * m.y) / k), vec2(dot(n.xz, to), (dot(n.xz, way) + per * n.y) / k), m.w, n.w, s));
			}
		} else {
			float up = per / k;
			at.x = abs(at.x);
			shut = limb(at, vec2(0.085, 0.04 * up), vec2(0.080, 0.86 * up), 0.055, 0.085, s);
			shut = max(shut, limb(at, vec2(0.02, 0.96 * up), vec2(0.05, 1.33 * up), 0.13, 0.135, s));
			shut = max(shut, limb(at, vec2(0.185, 1.40 * up), vec2(0.225, 0.86 * up), 0.052, 0.040, s));
			shut = max(shut, limb(at, vec2(0.0, 1.44 * up), vec2(0.0, 1.56 * up), 0.060, 0.055, s));
			shut = max(shut, limb(at, vec2(0.0, 1.62 * up), vec2(0.0, 1.67 * up), 0.088, 0.098, s));
		}
		dim = 1.0 - 0.55 * exp(-dot(q, q) * 9.0);
	}
	vec3 lit = light_at(wp.xz, wp.xz, wp.y);
	float sun = day_ground(lit.r, wp, CAMERA_POSITION_WORLD);
	vec2 a = lit.gb;
	a *= a * 2.0;
	const vec3 eye = vec3(0.30, 0.59, 0.11);
	// indoors and under the floors of the old monuments the map of the open ground is black: only the soft shade underneath is left there
	float s0 = dot(sun_c, eye) * sun, k0 = dot(sky_c, eye) * corner(a.r) + dot(thrown(), eye), l0 = dot(lamp_c, eye) * a.g;
	float f = (s0 * (1.0 - shut) + k0 * dim + l0 * mix(1.0, dim, 0.7)) / (s0 + k0 + l0);
	ALBEDO = vec3(0.0);
	ALPHA = (1.0 - (OUTPUT_IS_SRGB ? pow(f, 0.52) : f)) * pale;
}
