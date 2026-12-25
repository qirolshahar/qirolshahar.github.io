shader_type spatial;
render_mode unshaded, shadows_disabled;
// Slopes, foothills, the drop, the valley and the far ridges: their colour and light from Blender, with fine stone on
// top close by.
#include "res://shaders/hill_air.gdshaderinc"
uniform sampler2D col_map : filter_linear_mipmap_anisotropic, repeat_disable;   // colour, and how much sun falls on it
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D steep : filter_linear_mipmap_anisotropic, repeat_enable;      // how light, and which way it leans
uniform sampler2D scree : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float fine = 0.65;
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
	vec3 q = abs(wn);
	// the picture was taken from above: on a steep face it is stretched, so there it gives only the broad colour
	// and close by, where its points would show as streaks, the stone's own picture takes over
	float near = strip ? 0.0 : 1.0 - smoothstep(18.0, 75.0, distance(wp, CAMERA_POSITION_WORLD));
	vec2 uv = strip ? UV2 : UV;
	float bias = strip ? 0.0 : max(2.2 * smoothstep(0.80, 0.50, q.y), near * 2.6);
	vec4 t = texture(col_map, uv, bias);
	vec3 c = t.rgb * t.rgb;
	// dry grass and loess, as the hills by the city are in summer
	c = mix(c, dot(c, vec3(0.34, 0.52, 0.14)) * vec3(1.26, 1.02, 0.66), 0.62);
	float sun = kept(near > 0.0 ? texture(col_map, uv, min(bias, 0.8)).a : t.a);
	vec3 amb = around(texture(amb_map, uv).rg);
	float r = 1.0;
	if (fine > 0.0) {
		float side = smoothstep(-0.12, 0.12, q.x - q.z);
		float low = smoothstep(0.62, 0.86, q.y);
		if (low < 1.0) {
			vec3 a = texture(steep, vec2(wp.x, -wp.y) / 9.0).rgb;
			vec3 b = texture(steep, vec2(wp.z, -wp.y) / 9.0).rgb;
			vec2 na = a.gb * 2.0 - 1.0, nb = b.gb * 2.0 - 1.0;
			float ra = a.r * 2.0 * (1.0 + na.x * to_sun.x * 0.9 + na.y * 0.45);
			float rb = b.r * 2.0 * (1.0 + nb.x * to_sun.z * 0.9 + nb.y * 0.45);
			r = mix(ra, rb, side);
		}
		if (low > 0.0) {
			vec3 a = texture(scree, wp.xz / 26.0).rgb;
			vec2 n = a.gb * 2.0 - 1.0;
			r = mix(r, a.r * 2.0 * (1.0 + (n.x * to_sun.x - n.y * to_sun.z) * 1.1), low);
		}
		if (near > 0.0) {
			// a second, closer look at the same stone
			vec3 a = texture(scree, (q.y > 0.6 ? wp.xz : (q.x > q.z ? wp.zy : wp.xy)) / 5.3).rgb;
			r *= mix(1.0, a.r * 2.0 * (1.0 + (a.g * 2.0 - 1.0) * 0.3 + (a.b * 2.0 - 1.0) * 0.25), near * 0.6);
			// the scrub's orange is a far-off colour: beside the road it is dry earth
			c = mix(c, dot(c, vec3(0.35, 0.5, 0.15)) * vec3(1.42, 0.94, 0.56), near * 0.6);
		}
		r = mix(1.0, max(r, 0.25), mix(fine, fine * 0.9, near));
	}
	vec3 col = c * mix(1.0, 0.60, wet) * r * (sun_c / to_sun.y * sun + amb);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
