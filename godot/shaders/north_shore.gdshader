shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The banks and islands of the Qoradaryo: washed pebbles and gravel, sand where the stream is slow, wet and dark at the water's edge.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/shr_bridge.gdshaderinc"
uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float sandy = 0.0;
varying vec3 wp;
varying vec3 wn;
varying vec4 haze;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec2 p = wp.xz;
	float a = texture(noise, p * 0.0113).r;
	float b = texture(noise, p.yx * 0.047 + 0.3).g;
	float m = clamp((a * 0.6 + b * 0.4 - 0.5) * 5.0 + 0.5 + (sandy - 0.5) * 0.9, 0.0, 1.0);
	vec3 peb = dec(texture(stuff, vec3(p / 1.8, 6.0)).rgb);
	peb = mix(peb, dec(texture(stuff, vec3(p.yx / 5.1 + 0.2, 6.0)).rgb), 0.35);
	vec3 snd = dec(texture(stuff, vec3(p / 2.3, 8.0)).rgb);
	vec3 base = mix(peb, snd, m) * (0.72 + 0.56 * a) * (0.84 + 0.32 * b);
	// thin grass and reed where the floods do not come every year
	float g = smoothstep(0.56, 0.66, texture(noise, p * 0.0051 + 0.6).b * 0.6 + b * 0.4) * (1.0 - sandy);
	base = mix(base, vec3(0.105, 0.115, 0.055) * (0.6 + 0.9 * b), g * 0.75);
	vec2 li = beneath(on_bridge(wp));
	vec3 n = normalize(wn);
	n = n.y < 0.0 ? -n : n;
	vec3 col = base * mix(1.0, 0.62, wet) * (sun_c / to_sun.y * max(dot(n, to_sun), 0.0) * li.r + sky_c * li.g);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
