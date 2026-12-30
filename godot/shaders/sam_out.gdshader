shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The quarters round the city (Outskirts): plastered walls with their windows, slate and tin roofs, yard walls and gates.
// UV: along the wall in windows (along the ground in metres) and metres above the floor; UV2: the house's own number, what it is.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec4 haze;
varying flat float kind;
varying flat float seed;
float dice(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void vertex() {
	kind = floor(UV2.y + 0.5);
	seed = UV2.x;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
	if (kind > 4.5) {
		// yards and streets lie on land that is only roughly known: they are drawn a little nearer to the eye than they are
		vec3 to = CAMERA_POSITION_WORLD - wp;
		float d = length(to);
		VERTEX += to / d * min(0.4 + 0.02 * d, 0.5 * d);
	}
}
void fragment() {
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 at = vec2(dot(wp.xz, vec2(n.z, -n.x)), wp.y);
	if (abs(n.y) > 0.3) at = wp.xz;
	float big = texture(noise, at * 0.021 + seed).r - 0.5;
	float mid = texture(noise, at * 0.093 + seed * 3.0).g - 0.5;
	vec3 base = COLOR.rgb * (1.0 + 0.42 * big + 0.34 * mid);
	float up = UV.y;
	float glass = 0.0;
	float glow = 0.0;
	float shade = 1.0;
	if (kind < 0.5 || kind == 3.0) {
		bool flats = kind > 1.0;
		float tall = flats ? 3.0 : 3.1;
		float level = max(floor(up / tall), 0.0);
		vec2 p = vec2(fract(UV.x) - 0.5, up - level * tall - 1.62);
		vec2 w = max(vec2(fwidth(UV.x), fwidth(up)), vec2(1e-4));
		float r = dice(vec2(floor(UV.x) + seed * 91.0, level * 7.0 + seed * 53.0));
		float has = (flats || r > 0.24) && up < 14.6 && !(up > 3.9 && !flats && up < 4.0) ? 1.0 : 0.0;
		vec2 half_ = flats ? vec2(0.27, 0.72) : vec2(0.23, 0.70);
		vec2 q = (half_ - abs(p)) / w;
		float hole = clamp(q.x + 0.5, 0.0, 1.0) * clamp(q.y + 0.5, 0.0, 1.0);
		vec2 q2 = (half_ - vec2(0.030, 0.075) - abs(p)) / w;
		float pane = clamp(q2.x + 0.5, 0.0, 1.0) * clamp(q2.y + 0.5, 0.0, 1.0) * (1.0 - clamp(0.5 + (0.016 - abs(p.x + 0.04)) / w.x, 0.0, 1.0) * clamp(1.6 - w.x * 12.0, 0.0, 1.0));
		float far = smoothstep(0.35, 0.9, max(w.x, w.y * 0.4));
		hole = mix(hole, half_.x * half_.y * 4.0 / tall, far) * has;
		pane = mix(pane, half_.x * half_.y * 3.2 / tall, far) * has;
		base = mix(base, vec3(0.50, 0.49, 0.46), hole);
		glass = pane;
		glow = pane * step(0.60, fract(r * 17.0));
		if (flats) base *= 1.0 - 0.18 * clamp(1.0 - abs(fract(up / 3.0) - 0.02) * 3.0 / (0.05 + w.y), 0.0, 1.0) * (1.0 - far);     // joints between the slabs
		float low = 1.0 - smoothstep(0.35, 0.55, up + 0.2 * mid);
		base = mix(base, vec3(0.20, 0.19, 0.175), low * 0.7);
	} else if (kind == 1.0) {
		base = rusted(base, 0.5 + big);
		// slate in sheets, or tin in strips: ribs down the slope, a step where one sheet lies on the next
		float w = fwidth(UV.x);
		float rib = 0.5 + 0.5 * sin(UV.x * 6.2831853 / 0.36);
		base *= 1.0 - 0.20 * rib * (1.0 - smoothstep(0.10, 0.25, w));
		float step_ = fract(up / 1.45);
		base *= 1.0 - 0.22 * smoothstep(0.90, 1.0, step_) * (1.0 - smoothstep(0.2, 0.6, fwidth(up)));
		base *= 1.0 - 0.35 * clamp(texture(noise, vec2(UV.x * 0.21 + seed, up * 0.03)).b * 1.6 - 0.8, 0.0, 0.6);
	} else if (kind == 2.0) {
		float w = fwidth(up);
		base = mix(base, base * vec3(0.70, 0.66, 0.60), smoothstep(1.98, 2.02, up));
		base *= 1.0 - 0.12 * step(0.93, fract(UV.x / 2.6)) * (1.0 - smoothstep(0.1, 0.5, w));
	} else if (kind == 4.0) {
		float w = fwidth(UV.x);
		base *= 1.0 - 0.35 * smoothstep(0.42, 0.5, abs(fract(UV.x / 0.30) - 0.5)) * (1.0 - smoothstep(0.05, 0.2, w));
		base *= 1.0 - 0.7 * clamp(1.0 - abs(UV.x - 1.5) / max(0.03, w), 0.0, 1.0);
	} else if (kind == 6.0) {
		base = mix(base, vec3(0.24, 0.215, 0.175), clamp(1.0 - up * 0.2 + mid * 2.0 - 0.75, 0.0, 0.6));
	}
	if (kind < 4.5 && kind != 1.0) {
		float foot = 1.0 - smoothstep(0.0, 0.8, up + 0.5 * mid);
		base = mix(base, vec3(0.19, 0.16, 0.12), foot * 0.35);
		shade = mix(1.0, 0.74, 1.0 - smoothstep(-0.1, 0.7, up));
	}
	if (dot(n, look) > 0.0) n = -n;                       // (yard walls are one sheet: whichever side one looks at)
	float sun = max(dot(n, to_sun), 0.0) / to_sun.y;
	float open = 0.55 + 0.45 * n.y;
	vec3 col = base * (sun_c * (sun + 0.10 * (1.0 - abs(n.y))) + sky_c * open + lamp_c * 0.10 * (1.0 - n.y)) * shade;
	if (glass > 0.0) {
		vec3 rd = reflect(look, n);
		float f = 0.08 + 0.92 * pow(1.0 - abs(dot(look, n)), 5.0);
		vec3 room = vec3(0.055, 0.050, 0.044) * (sky_c * 1.6 + sun_c * 0.25) + sky_of(vec3(rd.x, abs(rd.y) * 0.5 + 0.08, rd.z)) * (f + 0.10);
		col = mix(col, room + vec3(1.0, 0.62, 0.27) * 0.55 * night * glow, glass);
	}
	if (wet > 0.0 && n.y > 0.6) col *= mix(1.0, 0.55, wet);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
