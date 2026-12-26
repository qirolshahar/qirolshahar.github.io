shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The crowns of Samarkand's trees near by: bent cards with photographed twigs. How much sun reaches every card
// is known for sixteen turns of the tree; the light that comes through the leaves glows when you look towards the sun.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2DArray twigs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int kind = 0;
uniform float wind = 1.0;
varying vec3 wp;
varying vec4 haze;
varying flat float pic;
varying float sun;
varying float sk;
varying vec3 tone;
varying float lit;
void vertex() {
	int k = int(INSTANCE_CUSTOM.x + 0.5);
	vec4 s = k < 4 ? CUSTOM0 : k < 8 ? CUSTOM1 : k < 12 ? CUSTOM2 : CUSTOM3;
	int c = k - (k / 4) * 4;
	sun = (c == 0 ? s.r : c == 1 ? s.g : c == 2 ? s.b : s.a) * INSTANCE_CUSTOM.z;
	sk = 0.11 + 0.89 * COLOR.r;                        // (some light always gets in from the sunny ground)
	pic = floor(COLOR.g * 4.0 + 0.5) + float(kind * 4);
	float r = COLOR.b;
	float q = fract(INSTANCE_CUSTOM.y * 7.13 + r * 0.35);
	tone = mix(vec3(0.86, 0.96, 0.90), vec3(1.22, 1.06, 0.80), q);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = TIME * 1.7 + at.x * 0.23 + at.z * 0.19 + r * 6.28;
	at += vec3(sin(w), 0.35 * sin(w * 1.7), cos(w * 0.8)) * (0.05 + 0.09 * COLOR.a) * wind;
	wp = at;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	lit = INSTANCE_CUSTOM.w * clamp(1.15 - COLOR.a * 2.6, 0.0, 1.0);
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec4 t = texture(twigs, vec3(UV, pic));
	if (t.a < 0.42) discard;
	vec3 base = dec(t.rgb) * tone;
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	float through = max(dot(look, to_sun), 0.0);
	through *= through;
	vec3 col = base * (sun_c * sun * (0.62 + 0.75 * through) + sky_c * sk * 1.25 + lamp_c * lit * 0.5);
	col += base * base * vec3(3.2, 3.4, 0.7) * sun_c * (sun * (0.35 + 1.5 * through));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
