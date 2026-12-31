shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The quarters round the city (Outskirts): plastered walls with their windows, slate and tin roofs, yard walls and gates.
// UV: along the wall in windows (along the ground in metres) and metres above the floor; UV2: the house's own number, what it is.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray front : filter_linear_mipmap_anisotropic, repeat_enable;      // the town's own fronts: brick, windows, frames
// which pictures these houses wear: number, windows across, metres a storey; and the picture's mean colour, which the house's paint takes the place of
const vec3 WEAR[6] = vec3[6](vec3(60.0, 2.0, 3.45), vec3(33.0, 2.0, 3.3), vec3(35.0, 2.0, 3.3), vec3(43.0, 3.0, 3.4), vec3(55.0, 4.0, 6.0), vec3(47.0, 4.0, 6.0));
const vec3 MEAN[6] = vec3[6](vec3(0.456, 0.371, 0.275), vec3(0.413, 0.332, 0.238), vec3(0.296, 0.238, 0.188), vec3(0.440, 0.418, 0.397), vec3(0.651, 0.638, 0.617), vec3(0.679, 0.679, 0.665));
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
		int w = flats ? 4 + int(seed * 1.99) : seed < 0.30 ? 0 : seed < 0.52 ? 1 : seed < 0.72 ? 2 : 3;
		vec3 q = WEAR[w];
		float high = max(up, 0.0) / q.z;
		float level = floor(high);
		vec4 t = texture(front, vec3(UV.x / q.y, 1.0 - clamp(fract(high), 0.01, 0.99), q.x), -0.4);
		base *= min(dec(t.rgb) / MEAN[w], vec3(2.2));
		glass = up > 0.4 ? t.a : 0.0;
		float r = dice(vec2(floor(UV.x) + seed * 91.0, (flats ? floor(up / 3.0) : level) * 7.0 + seed * 53.0));
		glow = glass * step(0.60, fract(r * 17.0));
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
		if (seed > 0.45) base *= min(dec(texture(front, vec3(UV.x / 8.0, 1.0 - clamp(up / 2.4, 0.01, 0.99), 62.0)).rgb) / vec3(0.527, 0.423, 0.301), vec3(1.7));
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
	float sun = max(dot(n, to_sun), 0.0) / to_sun.y * (turned > 0.0 ? mix(1.0, sun_in_air(wp, n, CAMERA_POSITION_WORLD), turned) : 1.0);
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
