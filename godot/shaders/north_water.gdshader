shader_type spatial;
render_mode unshaded, shadows_disabled;
// The Qoradaryo, Shirin's lagoon and its pools: deep green-blue water that mirrors the city's sky, ruffled by the wind,
// with the sun's glitter on it, under the city's own sun, sky and air.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/shr_bridge.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(0.05, 0.16, 0.16);
uniform float rough = 0.0;                       // small ripples and glitter near by (the lagoon)
uniform float flow = 0.35;                       // how fast the ripples drift (m/s)
varying vec3 wp;
varying vec4 haze;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
float hgt(vec2 p) {
	vec2 d = vec2(0.6, 0.8) * TIME * flow;
	return texture(noise, (p + d) / 23.0).r * 0.6 + texture(noise, (p * 1.7 - d * 1.3) / 9.0).r * 0.4 + rough * 0.20 * texture(noise, (p * 1.3 + d.yx * 2.1) / 3.4).g;
}
void fragment() {
	float e = 0.35;
	float h0 = hgt(wp.xz);
	vec3 n = normalize(vec3((h0 - hgt(wp.xz + vec2(e, 0.0))) * 0.9, 1.0, (h0 - hgt(wp.xz + vec2(0.0, e))) * 0.9));
	vec3 eye = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 r = reflect(eye, n);
	r.y = abs(r.y);
	float f = 0.03 + 0.97 * pow(1.0 - max(dot(-eye, n), 0.0), 5.0);
	vec2 br = on_bridge(wp);
	vec2 under = beneath(br + n.xz * 5.0);      // the bridge's shade lies in the water, and it hides the sky overhead
	float shallow = exp(min(from_water(br), 0.0) / 9.0) * step(from_water(br), 20.0) * (1.0 - min(rough * 9.0, 1.0));
	vec3 body = mix(deep, vec3(0.175, 0.175, 0.105), shallow * 0.75) * (sun_c * to_sun.y * 0.9 * under.r + sky_c * 1.2 * under.g);
	vec3 col = mix(body, mix(sky_of(r) * mix(0.30, 1.0, under.g), sky_c * vec3(0.5, 0.6, 0.9), night * 0.9) + lamp_c * 0.06, clamp(f, 0.0, 0.85));
	// darker and lighter lanes the wind draws over the lagoon
	col *= 1.0 + rough * 1.1 * (texture(noise, wp.xz * vec2(0.0042, 0.0105) + TIME * 0.002).b - 0.5);
	float g = pow(max(dot(r, to_sun), 0.0), 380.0) * (1.0 - night);
	if (rough > 0.0) {
		float tw = texture(noise, wp.xz * 0.55 + TIME * vec2(0.09, 0.05)).r * texture(noise, wp.xz * 0.37 - TIME * vec2(0.05, 0.08)).g;
		g += rough * smoothstep(0.36, 0.52, tw) * pow(max(dot(normalize(r * vec3(1.0, 0.55, 1.0)), normalize(to_sun * vec3(1.0, 0.55, 1.0))), 0.0), 14.0) * 0.30 * (1.0 - night);
	}
	col += sun_c * g * 6.0 * under.r;
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
