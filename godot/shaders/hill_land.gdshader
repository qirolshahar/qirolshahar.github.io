shader_type spatial;
render_mode unshaded, shadows_disabled;
// Slopes, foothills and the drop: how light they are in the large and the sun on them from Blender, what they are made
// of from the scans (hill_stone).
#include "res://shaders/hill_air.gdshaderinc"
#include "res://shaders/hill_stone.gdshaderinc"
uniform sampler2D col_map : filter_linear_mipmap_anisotropic, repeat_disable;   // colour, and how much sun falls on it
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform bool strip = false;
varying vec3 wp;
varying vec3 wn;
varying vec4 haze;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 n = normalize(wn);
	vec2 uv = strip ? UV2 : UV;
	// (the picture was taken from above: on a steep face only its broad light is of use)
	float steep = smoothstep(0.90, 0.55, n.y);
	vec3 t = texture(col_map, uv, strip ? 2.0 : 3.2).rgb;
	float broad = dot(t * t, vec3(0.34, 0.52, 0.14)) / 0.165;
	float sun = kept(texture(col_map, uv, strip ? 0.5 : steep * 2.6).a);
	vec3 amb = around(texture(amb_map, uv).rg);
	vec3 c, nn;
	stones(wp, n, c, nn);
	c *= clamp(mix(1.0, broad, 0.55), 0.55, 1.5);
	if (turned > 0.0) sun = mix(sun, max(dot(n, to_sun), 0.0) * sun_on_ground(wp, CAMERA_POSITION_WORLD), turned);
	vec3 col = c * mix(1.0, 0.60, wet) * (sun_c / to_sun.y * (sun * relief(n, nn)) + amb * (0.72 + 0.28 * nn.y / max(n.y, 0.3)));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
