shader_type spatial;
render_mode unshaded, shadows_disabled;
// The roadway of the bridge to Shirin, its ramp and the highway beneath: asphalt with the marks of its traffic, lines, seams, joints of
// steel, under the city's sun and air, in the shade of the pylons, cables, rails and lamps, with that and the headlights of the nearest cars.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
#include "res://shaders/shr_bridge.gdshaderinc"
uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying vec4 haze;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec2 br = on_bridge(wp);
	float h = wp.y + 66.0;
	float deck = step(abs(br.x), 11.6) * step(-332.0, br.y) * step(br.y, 536.0) * step(0.42, h);
	float o = br.x;
	vec3 look = CAMERA_POSITION_WORLD - wp;
	float dist = length(look);
	look /= dist;
	float v = texture(noise, br * vec2(0.021, 0.0067)).r - 0.5;
	float v2 = texture(noise, br * 0.13).g - 0.5;
	vec3 base = mix(dec(texture(stuff, vec3(br / 4.0, 10.0)).rgb), dec(texture(stuff, vec3(br.yx / 5.7 + 0.37, 10.0)).rgb), smoothstep(-0.12, 0.12, v2));
	base *= 1.0 + 0.55 * v + 0.30 * v2;
	float px = max(fwidth(o), 0.01);
	float py = max(fwidth(br.y), 0.01);
	if (deck > 0.5) {
		// two polished tracks in each lane, and the dark line of oil between them
		float lane = fract(abs(o) / 3.6) - 0.5;
		float tr = abs(abs(lane) * 3.6 - 0.86);
		base *= 1.0 - 0.20 * (1.0 - smoothstep(0.12, 0.46, tr)) * (0.75 + v2);
		base *= 1.0 - 0.17 * (1.0 - smoothstep(0.05, 0.42, abs(lane) * 3.6)) * (0.8 + 1.4 * v2);
		// the seam between two widths of asphalt; bitumen over the cracks
		float seam = abs(abs(o) - 5.42 - 0.05 * sin(br.y * 0.31));
		base = mix(base, vec3(0.022), 0.75 * clamp((0.035 - seam) / px + 0.5, 0.0, 1.0) * smoothstep(0.44, 0.52, texture(noise, vec2(br.y * 0.013, 0.3)).r));
		float cr = abs(br.y - 19.0 * floor(br.y / 19.0 + 0.5) - 0.10 * sin(o * 0.83 + br.y * 0.02) - 0.05 * sin(o * 2.9) - 0.03 * sin(o * 7.7));
		base = mix(base, vec3(0.022), 0.7 * clamp((0.022 - cr) / py + 0.5, 0.0, 1.0) * step(0.62, fract(sin(floor(br.y / 19.0 + 0.5) * 12.99 + floor(o / 3.6) * 4.1) * 43758.5)));
		// dust along the kerbs
		base = mix(base, vec3(0.21, 0.18, 0.135), 0.55 * smoothstep(10.5, 11.5, abs(o) + v2 * 0.7));
	}
	// the way into the town: two lanes a side, the outer ones run out between the bridge and it
	float town = step(535.9, br.y) * step(br.y, 586.5) * step(abs(o), 8.1) * step(2.2, h) * step(h, 2.7);
	float on_road = max(deck, town);
	float in_town = smoothstep(497.0, 533.0, br.y);
	float paint = clamp((0.075 - abs(abs(o) - mix(10.72, 7.45, in_town))) / px + 0.5, 0.0, 1.0);          // edge lines
	paint = max(paint, clamp((0.075 - abs(abs(o) - 0.62)) / px + 0.5, 0.0, 1.0));       // beside the barrier
	float dash = clamp((3.0 - abs(mod(br.y, 12.0) - 6.0)) / py + 0.5, 0.0, 1.0);
	paint = max(paint, clamp((0.065 - abs(abs(o) - 3.72)) / px + 0.5, 0.0, 1.0) * dash);
	paint = max(paint, clamp((0.065 - abs(abs(o) - 7.22)) / px + 0.5, 0.0, 1.0) * dash * step(br.y, 500.0));
	paint *= 0.62 + 0.38 * smoothstep(0.30, 0.55, texture(noise, br * 0.43).r + 0.12);       // worn
	base = mix(base, vec3(0.62, 0.61, 0.57), paint * on_road * 0.88);
	float metal = 0.0;
	if (deck > 0.5) {
		// joints of steel fingers over every third pier
		float j = br.y - (floor((br.y + 204.1) / 114.0 + 0.5) * 114.0 - 204.1);
		float in_ = clamp((0.20 - abs(j)) / py + 0.5, 0.0, 1.0);
		float teeth = step(abs(j) - 0.02, 0.07 * abs(fract(o * 5.0) - 0.5) * 2.0);
		base = mix(base, mix(vec3(0.30, 0.30, 0.31), vec3(0.012), teeth), in_);
		base = mix(base, vec3(0.30, 0.295, 0.28), clamp((0.62 - abs(j)) / py + 0.5, 0.0, 1.0) * (1.0 - in_) * 0.75);
		metal = in_ * (1.0 - teeth) * 0.35;
	}
	vec2 li = deck > 0.5 ? on_deck(br) : h < 3.0 ? beneath(br) : vec2(1.0, 0.94);
	vec3 cs = dist < 140.0 ? car_shade(wp) : vec3(1.0, 1.0, 0.0);
	vec3 n = normalize(wn);
	float lit = max(dot(n, to_sun), 0.0) / to_sun.y * cs.x * li.r * day_air(1.0, wp, vec3(0.0, 0.6, 0.0), CAMERA_POSITION_WORLD);
	vec3 col = base * mix(1.0, 0.55, wet) * (sun_c * lit + sky_c * li.g * cs.y * 1.06 + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps));
	if (lamp_c.r > 0.001) col += base * lamp_c * (deck > 0.5 ? bridge_lamps(br, 0.0, vec3(0.0, 0.0, 1.0)) * 1.15 : 0.12);
	float fr = max(0.045 + metal, wet * 0.18) * (0.1 + 0.9 * pow(1.0 - max(dot(look, n), 0.0), 4.0)) + metal * 0.4;
	col = mix(col, sky_of(reflect(-look, n)) * li.g, min(fr, 0.8));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
