shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The cast lattice along the bridge over the railway and in the vases of its lamps: a picture of what is metal and what
// is air (tools/samarkand/blender/north/lattice.py). It is blended, not cut out: from afar it thins to a grey veil.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D lattice : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec4 haze;
varying float lay;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lay = COLOR.r * 255.0;
	haze = air(wp, CAMERA_POSITION_WORLD);
}

void fragment() {
	float a = lay < 0.5 ? texture(lattice, vec2(UV.x / 1.5, UV.y / 0.92)).r : texture(lattice, UV).g;
	vec3 lm = texture(light_map, UV2).rgb;
	float sun = lm.r / 0.6;
	vec2 s = lm.gb;
	s *= s * 2.0;
	vec3 base = COLOR.gba * (0.80 + 0.40 * texture(noise, wp.xz * 0.11 + wp.yy * 0.2).r);
	if (wet > 0.0) base *= 1.0 - 0.25 * wet;
	vec3 col = base * (sun_c * sun * 0.62 + sky_c * (s.r + 0.12) + vec3(1.0, 0.90, 0.74) * (s.g * 0.5 * smoothstep(0.25, 0.7, night)));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
	ALPHA = a;
}
