render_mode unshaded, shadows_disabled;
// The road to Shirin: grey asphalt with its lines (UV: metres along, metres to the right of the middle; UV2.x: half the
// width), under the city's sun and air, with the shade and headlights of the nearest cars.
#ifdef SHIRIN
#include "res://shaders/shr_light.gdshaderinc"
uniform sampler2D amb : filter_linear, repeat_disable;
uniform vec4 amb_area;
uniform vec3 to_u;
uniform vec3 to_v;
#else
#include "res://shaders/sam_air.gdshaderinc"
#endif
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2D asphalt : filter_linear_mipmap_anisotropic, repeat_enable;
// metres across (to the right) and along the bridge to Shirin, from the middle of its span over the M37
vec2 on_bridge(vec3 w) {
	vec2 e = vec2(w.x - 3809.71, -(w.z + 5362.09));
	return vec2(e.x * 0.96849 - e.y * 0.24904, e.x * 0.24904 + e.y * 0.96849);
}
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
	if (abs(br.x) < 12.05 && br.y > -329.0 && br.y < 534.0 && wp.y > -65.6) {
		discard;                                          // the bridge has a deck of its own (north_deck)
	}
	float half_w = UV2.x;
	float o = UV.y;
	vec3 d = texture(asphalt, vec2(UV.x, o) / 6.0).rgb;
	vec3 base = vec3(0.292, 0.304, 0.330) * (0.72 + 0.56 * d.r);
	// the shoulder past the edge line is dust
	float shoulder = smoothstep(half_w - 0.4, half_w + 0.1, abs(o));
	shoulder *= step(UV2.y, 0.25);                        // (a street with kerbs has none)
	base = mix(base, vec3(0.43, 0.39, 0.32) * (0.8 + 0.4 * d.r), shoulder);
	float px = max(fwidth(o), 0.01);
	float paint = 0.0;
	paint = max(paint, clamp((0.08 - abs(abs(o) - (half_w - 0.55))) / px, 0.0, 1.0));              // edge lines
	paint = max(paint, clamp((0.06 - abs(abs(o) - 0.14)) / px, 0.0, 1.0));                          // the double middle line
	float dash = step(fract(UV.x / 12.0), 0.5);
	for (float k = 3.6; k < 12.0; k += 3.6) {
		if (k < half_w - 1.4) {
			paint = max(paint, clamp((0.06 - abs(abs(o) - k)) / px, 0.0, 1.0) * dash);
		}
	}
	base = mix(base, vec3(0.80, 0.79, 0.74), paint * (1.0 - shoulder) * 0.9);
	if (UV2.y > 0.75) {
		// the kerb: stones of pale concrete a metre long, a paved strip behind them
		float strip = smoothstep(half_w + 0.38, half_w + 0.40, abs(o));
		float gap = 1.0 - smoothstep(0.006, 0.006 + max(fwidth(UV.x), 0.004), abs(fract(UV.x + 0.5) - 0.5));
		float tone = 0.94 + 0.12 * fract(sin(floor(UV.x) * 12.9898) * 43758.5453);
		base = mix(vec3(0.735, 0.725, 0.70) * tone, vec3(0.60, 0.585, 0.555), strip) * (0.86 + 0.28 * d.r);
		base *= 1.0 - 0.45 * gap * (1.0 - smoothstep(0.10, 0.5, fwidth(UV.x)));
		base *= mix(0.80, 1.0, smoothstep(half_w + 0.02, half_w + 0.12, abs(o)));      // dust and tyre marks at its foot
	}
	base = base * base;
	vec3 cs = car_shade(wp);
	float lit = max(dot(normalize(wn), to_sun), 0.0) * cs.x;
	float open = 1.0;
	vec3 lamp = vec3(0.0);
#ifdef SHIRIN
	// houses and trees throw their shade across it, and at night the lamps light it
	vec2 q2 = wp.xz - here.xz;
	vec2 am = texture(amb, (vec2(dot(to_u.xy, q2) + to_u.z, dot(to_v.xy, q2) + to_v.z) - amb_area.xy) / amb_area.zw).rg;
	float sun_ = sun_seen(wp, vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD);
	open = am.r * 0.55 + 0.45;
	lamp = lamp_c * am.g * 1.6;
#else
	float sun_ = day_ground(1.0, wp, CAMERA_POSITION_WORLD);
#endif
	vec3 col = base * mix(1.0, 0.55, wet) * (sun_c / to_sun.y * lit * sun_ + sky_c * 1.15 * open * cs.y + lamp + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps));
	vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
	float fr = max(0.03, wet * 0.18) * (0.1 + 0.9 * pow(1.0 - max(dot(look, wn), 0.0), 4.0));
	col = mix(col, sky_of(reflect(-look, wn)), min(fr, 0.8));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
