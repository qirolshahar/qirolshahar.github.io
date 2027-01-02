shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// the panes of the lift's shaft: almost clear, the sky and the trees across the street in them
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D ring : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 nw;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = mat3(MODEL_MATRIX) * NORMAL;
}
void fragment() {
	vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 n = normalize(nw);
	if (dot(n, look) < 0.0) n = -n;
	float pane = floor(UV.y / 3.05) + floor(UV.x / 1.7) * 3.0;
	float w = texture(noise, UV * 0.17).r - 0.5;
	vec3 r = reflect(-look, normalize(n + vec3(w * 0.03, fract(pane * 0.37) * 0.03 - 0.015, w * 0.03)));
	float el = asin(clamp(r.y, -1.0, 1.0)) * 57.29578;
	vec3 c = dec(textureLod(ring, vec2(atan(r.x, -r.z) / 6.2831853, clamp((48.0 - el) / 62.0, 0.01, 0.99)), 1.0).rgb) * (sky_c / vec3(0.31, 0.37, 0.47)) * 1.25;
	c = mix(c, sky_of(r), smoothstep(20.0, 34.0, el));
	float k = 0.10 + 0.62 * pow(1.0 - max(dot(n, look), 0.0), 5.0);
	c += sun_c * pow(max(dot(r, to_sun), 0.0), 600.0) * 6.0;
	// dust and the marks of rain
	float dust = smoothstep(0.45, 0.85, texture(noise, vec2(UV.x * 0.9, UV.y * 0.11)).g) * 0.07;
	c = mix(c, (sun_c * 0.5 + sky_c) * 0.45, dust / (k + dust));
	ALBEDO = seen(c, OUTPUT_IS_SRGB);
	ALPHA = clamp(k + dust, 0.0, 1.0);
}
