shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;   // (where the scan has no back its inner side shows rather than the sky)
// The scanned statue of Amir Temur: its photographs under the city's light.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2DArray skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray lit : filter_linear_mipmap, repeat_enable;
uniform float layer = 0.0;
uniform float flood = 5.0;
varying vec4 haze;
varying float day;                                    // what the sun does to it where it stands now
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 nw = normalize(mat3(MODEL_MATRIX) * NORMAL);
	day = turned > 0.0 ? max(dot(nw, to_sun), 0.0) / to_sun.y * sun_in_air(at, nw * 0.5, CAMERA_POSITION_WORLD) : 0.0;
	haze = air((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 base = dec(texture(skin, vec3(UV, layer)).rgb);
	vec3 li = texture(lit, vec3(UV, layer)).rgb;
	li.gb *= li.gb * 2.0;
	li.g = max(li.g, 0.085);
	// what the sunlit square throws back into the shade; at night floodlights stand before it
	vec3 back = sun_c * vec3(0.105, 0.092, 0.070) * sqrt(li.g * 0.5);
	vec3 col = base * (sun_c * (mix(li.r * 1.111, day, turned) * COLOR.b) + sky_c * li.g + back + lamp_c * li.b * flood);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
