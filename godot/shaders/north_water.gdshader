shader_type spatial;
render_mode unshaded, shadows_disabled;
// The Qoradaryo, Shirin's lagoon and its pools: deep green-blue water that mirrors the city's sky, ruffled by the wind,
// with the sun's glitter on it, under the city's own sun, sky and air.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(0.03, 0.17, 0.25);
uniform float flow = 0.35;                       // how fast the ripples drift (m/s)
varying vec3 wp;
varying vec4 haze;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
float hgt(vec2 p) {
	vec2 d = vec2(0.6, 0.8) * TIME * flow;
	return texture(noise, (p + d) / 23.0).r * 0.6 + texture(noise, (p * 1.7 - d * 1.3) / 9.0).r * 0.4;
}
void fragment() {
	float e = 0.35;
	float h0 = hgt(wp.xz);
	vec3 n = normalize(vec3((h0 - hgt(wp.xz + vec2(e, 0.0))) * 0.9, 1.0, (h0 - hgt(wp.xz + vec2(0.0, e))) * 0.9));
	vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 r = reflect(eye, n);
	r.y = abs(r.y);
	float f = 0.03 + 0.97 * pow(1.0 - max(dot(-eye, n), 0.0), 5.0);
	vec3 body = deep * (sun_c * to_sun.y * 0.9 + sky_c * 1.2);
	vec3 col = mix(body, mix(sky_of(r), sky_c * vec3(0.5, 0.6, 0.9), night * 0.9) + lamp_c * 0.06, clamp(f, 0.0, 0.85));
	float g = pow(max(dot(r, to_sun), 0.0), 380.0) * (1.0 - night);
	col += sun_c * g * 6.0;
	ALBEDO = seen(mix(col, col * haze.a + haze.rgb, 0.5), OUTPUT_IS_SRGB);
}
