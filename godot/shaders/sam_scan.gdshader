shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;   // (behind a wall the scan has no back of, its inner side shows rather than the sky)
// The scanned monuments: Registan, Gur-e Amir, Bibi-Khanym, the statue. Their photographs under the city's light.
// Registan's square (corners with red 0) is paved anew, with green 0 as well it is lawn (under trees the photographs saw no ground): the photograph caught people and the shade of its own hour there.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2DArray skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray lit : filter_linear_mipmap, repeat_enable;
uniform float layer = 0.0;
uniform float flood = 5.0;
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sun_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
varying vec4 haze;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 col;
	float square = 1.0 - COLOR.r;
	if (square < 0.99) {
		vec3 base = dec(texture(skin, vec3(UV, layer)).rgb);
		vec3 li = texture(lit, vec3(UV, layer)).rgb;
		li.gb *= li.gb * 2.0;
		li.g = max(li.g, 0.085);
		// what the sunlit square throws back into the shaded fronts; at night floodlights stand before them
		vec3 back = sun_c * vec3(0.105, 0.092, 0.070) * sqrt(li.g * 0.5);
		col = base * (sun_c * (li.r * 1.111 * COLOR.b) + sky_c * li.g + back + lamp_c * li.b * flood);
	}
	if (square > 0.01) {
		// along the square's own sides: small baked bricks between bands of pale stone
		vec2 q = mat2(vec2(0.9843, 0.1765), vec2(-0.1765, 0.9843)) * (wp.xz - vec2(839.0, -220.0));
		vec2 w = max(fwidth(q), vec2(0.0001));
		vec2 e = abs(fract(q / 6.0) - 0.5) * 6.0;
		vec2 b2 = smoothstep(vec2(2.80) - w, vec2(2.80) + w, e);
		float band = max(b2.x, b2.y);
		vec3 base = dec(texture(tex, vec3(q / 2.4, 6.0)).rgb) * mix(vec3(1.20, 1.15, 1.04), vec3(1.55, 1.50, 1.40), band * 0.75);
		float lawn = 1.0 - COLOR.g;
		if (lawn > 0.01) base = mix(base, dec(texture(tex, vec3(wp.xz / 3.1, 7.0)).rgb) * vec3(0.80, 0.86, 0.80), min(lawn / square, 1.0));
		float v = texture(noise, wp.xz * 0.0083).r;
		float v2 = texture(noise, wp.zx * 0.093).r;
		base *= (0.80 + 0.40 * v) * (0.86 + 0.28 * v2);
		vec2 m = (wp.xz - area.xy) / area.zw;
		vec2 a = texture(amb_map, m).rg;
		a *= a * 2.0;
		vec3 cs = car_shade(wp);
		vec3 c2 = base * (sun_c * (texture(sun_map, m).r * cs.x) + sky_c * (a.r * cs.y) + lamp_c * (a.g + 0.075) + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps));
		col = mix(col, c2, square);
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
