shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The old monuments, built anew from drawings and photographs: glazed tiles, baked brick, marble.
// A corner's colour is its tint, its alpha the number of its tile; the light lies on a sheet of its own for each monument.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2DArray tile : filter_linear_mipmap_anisotropic, repeat_enable;     // a: how glossy the glaze is
uniform sampler2DArray lit : filter_linear, repeat_disable;                        // r: sun, g: sky, b: lamps and floodlights
uniform float sheet = 0.0;
varying vec4 haze;
varying vec3 wp;
varying vec3 nv;
varying flat float k;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nv = normalize(mat3(MODEL_MATRIX) * NORMAL);
	k = floor(COLOR.a * 255.0 + 0.5);
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec4 t = texture(tile, vec3(UV, k));
	vec3 li = texture(lit, vec3(UV2, sheet)).rgb;
	li.r *= 1.613;
	if (turned > 0.0) li.r = mix(li.r, max(dot(nv, to_sun), 0.0) / to_sun.y * sun_in_air(wp, nv, CAMERA_POSITION_WORLD), turned);
	li.gb *= li.gb * 2.0;
	vec3 base = dec(t.rgb) * COLOR.rgb * 1.5;
	vec3 col = base * (sun_c * li.r + sky_c * li.g + lamp_c * li.b);
	if (t.a > 0.05) {
		// every tile was laid by hand: each one leans a little its own way and catches the sky by itself
		vec2 c = UV * 48.0;
		vec2 h = fract(sin(vec2(dot(floor(c), vec2(12.9898, 78.233)), dot(floor(c), vec2(39.346, 11.135)))) * 43758.5453) - 0.5;
		float near = clamp(1.4 - 2.0 * max(fwidth(c.x), fwidth(c.y)), 0.0, 1.0);
		vec3 n = normalize(nv + vec3(h.x, h.y, h.x * h.y * 2.0) * 0.10 * near);
		vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
		vec3 rd = reflect(-look, n);
		float fr = 0.045 + 0.55 * pow(1.0 - abs(dot(look, n)), 5.0);
		col += t.a * (sky_of(rd) * fr * min(li.g * 1.3, 1.0) + sun_c * li.r * pow(max(dot(rd, to_sun), 0.0), 70.0) * 0.9);
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
