shader_type spatial;
render_mode unshaded, shadows_disabled;
// What lies round the mountain's foot: loose stone under the slopes, then low hills of dry grass out to the fields.
// COLOR.a: how near the slope is; UV: the mountain's shade and how much of the sky is seen.
#include "res://shaders/hill_air.gdshaderinc"
#include "res://shaders/hill_stone.gdshaderinc"
#include "res://shaders/steppe.gdshaderinc"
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
	// the stone runs out into the grass in tongues
	float k = COLOR.a + (texture(noise, wp.xz / 61.0).r - 0.5) * 0.9 * (1.0 - abs(COLOR.a * 2.0 - 1.0));
	k = smoothstep(0.25, 0.75, k) * step(0.004, COLOR.a);
	vec3 c = vec3(0.0), nn = n;
	if (k > 0.0) stones(wp, n, c, nn);
	if (k < 1.0) { c = mix(steppe(wp), c, k); nn = normalize(mix(n, nn, k)); }
	float sun = day_ground(UV.x, wp, CAMERA_POSITION_WORLD) * max(dot(nn, to_sun), 0.0);
	vec3 col = c * mix(1.0, 0.62, wet) * (sun_c / to_sun.y * sun + sky_c * (1.15 * UV.y));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
