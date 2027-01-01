shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// The shade that cars and people cast on Samarkand's ground, whose own light was worked out beforehand: one flat sheet
// under each of them, darker only where the sun and the sky really reach the place.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_sheets.gdshaderinc"
varying vec3 wp;
varying vec2 q;
varying flat vec4 box;       // half width, half length, height; to 0.4 a car, from 0.6 a person: the way between is how strong its shade is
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

void fragment() {
	float shut = 0.0, dim = 1.0;
	if (box.w < 0.5) {
		vec2 e = max(abs(q) - box.xy, 0.0);
		float deep = clamp(min(box.x - abs(q.x), box.y - abs(q.y)) / 0.4, 0.0, 1.0);
		dim = 1.0 - exp(-dot(e, e) * 7.0) * (0.58 + 0.38 * deep);
		shut = slab(q, lean, vec3(-box.x, 0.17, -box.y), vec3(box.x, box.z * 0.62, box.y), 0.10);
		shut = max(shut, slab(q, lean, vec3(-box.x * 0.80, box.z * 0.5, -box.y * 0.62), vec3(box.x * 0.80, box.z, box.y * 0.38), 0.14));
	} else {
		float per = length(lean);
		vec2 way = lean / per;
		float h = dot(q, way) / per;                 // the height of the body that shades this spot
		float c = abs(dot(q, vec2(-way.y, way.x)));
		float s = 0.03 + 0.03 * max(h, 0.0);
		float legs = (1.0 - smoothstep(0.085 - s, 0.085 + s, abs(c - 0.085))) * step(h, 0.95);
		float body = (1.0 - smoothstep(0.235 - s, 0.235 + s, c)) * smoothstep(0.78, 0.92, h) * (1.0 - smoothstep(1.42, 1.52, h));
		vec2 hd = vec2(c, (h - 1.62) * 0.9);
		float head = 1.0 - smoothstep(0.115 - s, 0.115 + s, length(hd));
		shut = max(max(legs, body), head) * step(0.0, h + 0.05);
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
