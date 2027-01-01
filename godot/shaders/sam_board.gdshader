shader_type spatial;
render_mode unshaded, shadows_disabled;
// Name boards over the doors: in the light of the wall they hang on, their letters (or the whole box) lit after dark.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D board : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D board_glow : source_color, filter_linear_mipmap_anisotropic, repeat_disable;     // what shines after dark: letters, neon, light thrown on the board
uniform sampler2D wall_light : filter_linear_mipmap, repeat_disable;
uniform sampler2D wall_lamp : filter_linear_mipmap, repeat_disable;
varying vec4 haze;
varying vec3 wp;
varying vec3 nw;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 base = texture(board, UV).rgb;
	if (OUTPUT_IS_SRGB) base = dec(base);
	vec3 li = vec3(texture(wall_light, UV2).rg, 0.0);
	if (lamp_c.r > 0.001) li.b = texture(wall_lamp, UV2).r;
	li.gb *= li.gb * 2.0;
	li.g = 0.42 + 0.58 * li.g;
	li.r = day_air(li.r, wp, nw, CAMERA_POSITION_WORLD);
	vec3 col = base * (sun_c * (li.r * max(dot(nw, to_sun), 0.0) / to_sun.y) + sky_c * li.g + lamp_c * li.b);
	vec3 glow = texture(board_glow, UV).rgb;
	if (OUTPUT_IS_SRGB) glow = dec(glow);
	col += glow * mix(0.3, 1.7, night);
	vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
	float fr = 0.03 + 0.30 * pow(1.0 - max(dot(look, nw), 0.0), 5.0);
	col += sky_of(reflect(-look, nw)) * fr * li.g * (1.0 - 0.8 * night);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
