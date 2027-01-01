shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The city's border wall, as round the yards and plots of the town: piers of yellow brick, plastered panels between them on
// a concrete footing, a cement coping on top. The plaster has weathered: blotches of another lime, rain run down from the
// coping, splashed dirt at the foot, here and there a piece fallen off and the brick behind it.
// UV: metres along the wall and above the ground; UV2.x what it is (0 panel, 1 coping, 2 pier, 3 the coping's edge,
// 4 the pier's cap, 5 a gate's sheet iron, 6 its frame, 7 its ornament, 8 the corrugated fence of a building site, 9 a white
// board, 10 its red edge), UV2.y the length's own number.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 nw;
varying vec4 haze;
varying flat float kind;
varying flat float me;
float dice(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
// bricks 25 x 6.5 cm with 1 cm of mortar, every second row half a brick on; 1 on a brick, 0 in the joint
vec3 bricks(vec2 at, out float joint) {
	vec2 b = at / vec2(0.26, 0.075);
	b.x += 0.5 * mod(floor(b.y), 2.0);
	vec2 f = fract(b);
	vec2 w = max(fwidth(b), vec2(1e-4));
	vec2 e = clamp((min(f, 1.0 - f) - vec2(0.02, 0.07)) / w, 0.0, 1.0);
	joint = 1.0 - e.x * e.y;
	float r = dice(floor(b) + me * 17.0);
	vec3 c = mix(vec3(0.60, 0.43, 0.28), vec3(0.70, 0.55, 0.36), r) * (0.86 + 0.24 * dice(floor(b) * 1.7 + 3.1));
	return mix(c, vec3(0.62, 0.60, 0.55), joint * (1.0 - smoothstep(0.4, 0.9, max(w.x, w.y))));
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	kind = floor(UV2.x + 0.5);
	me = UV2.y;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 n = nw;
	if (dot(n, look) > 0.0) n = -n;                       // (whichever side one looks at)
	vec2 at = UV;
	float big = texture(noise, at * vec2(0.045, 0.09) + me).r - 0.5;
	float mid = texture(noise, at * vec2(0.31, 0.42) + me * 3.0).g - 0.5;
	float fine = texture(noise, at * vec2(2.3, 2.9)).b - 0.5;
	float up = at.y;
	float j = 0.0;
	vec3 base;
	float shade = 1.0;
	if (kind == 0.0) {
		// lime plaster, each panel washed on another year; a concrete footing; streaks from the coping; dirt at the foot
		vec3 lime = mix(vec3(0.60, 0.54, 0.45), vec3(0.55, 0.52, 0.47), me) * (1.0 + 0.10 * (me - 0.5));
		base = lime * (1.0 + 0.40 * big + 0.20 * mid + 0.10 * fine);
		// where the plaster has come off: the brick behind
		float off = smoothstep(0.20, 0.24, texture(noise, at * vec2(0.36, 0.55) + me * 5.0).b - 0.42 + 0.10 * fine) * step(0.25, up) * step(up, 2.05);
		if (off > 0.0) {
			vec3 br = bricks(at, j);
			base = mix(base, br * 0.92, off);
			base *= 1.0 - 0.25 * (off * (1.0 - off) * 4.0);   // (a dark rim where it broke away)
		}
		// rain run down from the coping, more where the coping cracked
		float run = texture(noise, vec2(at.x * 1.9 + me, 0.13)).r;
		float streak = smoothstep(0.52, 0.78, run) * (1.0 - smoothstep(0.0, 1.6 + 0.9 * run, 2.25 - up));
		base *= 1.0 - 0.32 * streak * (0.7 + 0.6 * mid);
		// splash and dust at the foot
		base = mix(base, vec3(0.36, 0.31, 0.25), (1.0 - smoothstep(0.0, 0.55 + 0.35 * mid, up)) * 0.55);
		// the footing: cast concrete, a little proud, its top edge in the light
		float foot = 1.0 - smoothstep(0.24, 0.26, up + 0.01 * fine);
		vec3 con = vec3(0.52, 0.51, 0.48) * (1.0 + 0.30 * mid + 0.12 * fine);
		base = mix(base, con * (1.0 - 0.35 * (1.0 - smoothstep(-0.2, 0.25, up))), foot);
		base *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.035, abs(up - 0.255)));    // the shadow line over the footing
		// in the shade of the coping
		shade = 1.0 - 0.30 * smoothstep(2.12, 2.23, up);
	} else if (kind == 2.0) {
		base = bricks(at, j) * (1.0 + 0.18 * big);
		base = mix(base, vec3(0.36, 0.31, 0.25), (1.0 - smoothstep(0.0, 0.45 + 0.3 * mid, up)) * 0.5);
		shade = 1.0 - 0.15 * (1.0 - smoothstep(-0.5, 0.3, up));
	} else if (kind >= 5.0) {
		// oil paint on iron, each gate its own; dust and rust at the foot, where the rain splashes
		float w = me * 7.0;
		vec3 paint = w < 1.0 ? vec3(0.045, 0.175, 0.090) : w < 2.0 ? vec3(0.055, 0.155, 0.300) : w < 3.0 ? vec3(0.070, 0.300, 0.285) : w < 4.0 ? vec3(0.215, 0.100, 0.052)
			: w < 5.0 ? vec3(0.240, 0.042, 0.036) : w < 6.0 ? vec3(0.235, 0.245, 0.250) : vec3(0.090, 0.215, 0.120);
		if (kind == 7.0) paint = w < 3.0 ? vec3(0.46, 0.33, 0.09) : vec3(0.42, 0.42, 0.40);
		if (kind == 6.0) paint *= 0.78;
		if (kind == 8.0) {
			float wave = at.x * 31.4159;
			n = normalize(n + (cross(vec3(0.0, 1.0, 0.0), n)) * 0.75 * clamp(sin(wave) * 1.6, -1.0, 1.0) * (1.0 - smoothstep(0.25, 1.0, fwidth(at.x) * 8.0)));
			paint = vec3(0.075, 0.190, 0.370);
		}
		if (kind == 9.0) paint = vec3(0.72, 0.72, 0.70);
		if (kind == 10.0) paint = vec3(0.50, 0.035, 0.028);
		base = paint * (1.0 + 0.30 * big + 0.16 * mid + 0.10 * fine);
		if (kind < 9.0) {
			base = mix(base, vec3(0.20, 0.085, 0.035), smoothstep(0.16, 0.30, mid + 0.5 * fine - 0.45 * up) * 0.8);
			base = mix(base, vec3(0.34, 0.30, 0.24), (1.0 - smoothstep(0.0, 0.5 + 0.4 * mid, up)) * 0.40);
			base += 0.05 * smoothstep(0.1, 0.5, big + mid) * (1.0 - smoothstep(1.0, 2.4, up));
		}
	} else {
		// cement coping and the piers' caps, darkened by weather on top, a crack now and then
		base = vec3(0.50, 0.49, 0.46) * (1.0 + 0.36 * big + 0.20 * mid + 0.10 * fine);
		if (kind == 1.0) {
			float crack = 1.0 - smoothstep(0.0, 0.012 + fwidth(at.x), abs(fract(at.x / 1.6 + 0.37 * me) - 0.5) * 1.6);
			base *= 1.0 - 0.45 * crack;
			base *= 0.78;
		}
		if (kind == 4.0) base *= 0.84;
	}
	float sun = max(dot(n, to_sun), 0.0) / to_sun.y;
	float open = 0.55 + 0.45 * n.y;
	vec3 col = base * (sun_c * (sun + 0.06 * (1.0 - abs(n.y))) + sky_c * open + lamp_c * 0.12 * (1.0 - n.y)) * shade;
	if (wet > 0.0) col *= mix(1.0, n.y > 0.6 ? 0.55 : 0.72, wet);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
