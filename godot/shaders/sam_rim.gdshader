shader_type spatial;
render_mode unshaded, shadows_disabled;
// The country round the city, seen over its walls and from high up: fields, yards and roofs in plain colours, lit by the
// sun, sky and lamps of the hour.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool skinned = false;
varying vec3 wp;
varying vec3 nw;
varying vec4 haze;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 base = COLOR.rgb * (0.72 + 0.56 * texture(noise, wp.xz * 0.0061).r) * (0.80 + 0.40 * texture(noise, wp.zx * 0.071 + wp.y * 0.05).r);
	if (skinned) base *= dec(texture(skin, UV).rgb) * 4.0;
	float sun = max(dot(nw, to_sun), 0.0) / to_sun.y * (turned > 0.0 ? mix(1.0, sun_in_air(wp, nw, CAMERA_POSITION_WORLD), turned) : 1.0);
	float open = 0.55 + 0.45 * nw.y;
	vec3 col = base * (sun_c * sun + sky_c * open + lamp_c * COLOR.a * 0.6);
	if (wet > 0.0 && nw.y > 0.6) col *= mix(1.0, 0.55, wet);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
