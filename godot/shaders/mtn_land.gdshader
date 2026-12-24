shader_type spatial;
render_mode unshaded, shadows_disabled;
// Slopes, the drop, the valley and the far ridges: their colour already lit, with fine stone on top close by.
#include "res://shaders/mtn_air.gdshaderinc"
uniform sampler2D lit_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D steep : filter_linear_mipmap_anisotropic, repeat_enable;   // how light, and which way it leans
uniform sampler2D scree : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float reach = 5200.0;
uniform float fine = 0.65;
uniform bool strip = false;
varying vec3 wp;
varying vec3 wn;
varying vec4 haze;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD, reach);
}
void fragment() {
	vec3 q = abs(wn);
	// the picture was taken from above: on a steep face it is stretched, so there it gives only the broad colour
	// and close by, where its points would show as streaks, the stone's own picture takes over
	float near = strip ? 0.0 : 1.0 - smoothstep(18.0, 75.0, distance(wp, CAMERA_POSITION_WORLD));
	vec3 c = texture(lit_map, strip ? UV2 : UV, strip ? 0.0 : max(2.2 * smoothstep(0.80, 0.50, q.y), near * 2.6)).rgb;
	c *= c * 2.0;
	if (fine > 0.0) {
		float side = smoothstep(-0.12, 0.12, q.x - q.z);
		float low = smoothstep(0.62, 0.86, q.y);
		float r = 1.0;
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
		c *= mix(1.0, max(r, 0.25), mix(fine, fine * 0.9, near));
	}
	ALBEDO = seen(c * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
