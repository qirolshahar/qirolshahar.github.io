shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// The dry hills by the crash zone's motorway: colour and light worked out in Blender in one picture (its square root),
// photographed grass and gravel close to.
#include "res://shaders/zone_air.gdshaderinc"
uniform sampler2D land : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(land, UV).rgb;
	c *= c * 2.0;
	float d = length(wp - CAMERA_POSITION_WORLD);
	vec3 a = texture(grain, wp.xz * 0.27).rgb;
	vec3 b = texture(grain, wp.zx * 0.061 + 0.37).rgb;
	float n = clamp(1.25 - d / 110.0, 0.0, 1.0);
	float g = mix(1.0, mix(a.r, a.g, COLOR.r) * 2.0, n) * mix(1.0, mix(b.r, b.g, COLOR.r) * 2.0, 0.75);
	float hue = (a.b - 0.35) * n * (1.0 - COLOR.r);
	ALBEDO = shown(c * g * vec3(1.0 + hue * 0.35, 1.0, 1.0 - hue * 0.6), d, OUTPUT_IS_SRGB);
}
