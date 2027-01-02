shader_type spatial;
render_mode unshaded, shadows_disabled;
// Scanned cliffs: the scan's colour and relief, the sun as this very rock sees it (CUSTOM0: how the rock is turned;
// COLOR.b: whether it is used mirrored), and the light round it (COLOR.rg) and the sun's shadow (COLOR.a) for every corner.
#include "res://shaders/hill_air.gdshaderinc"
uniform sampler2D skin : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;
varying vec4 haze;
varying vec3 sun_in;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
	vec4 q = CUSTOM0;
	vec3 s = to_sun * (q.w * q.w - dot(q.xyz, q.xyz)) + 2.0 * (q.xyz * dot(q.xyz, to_sun) + q.w * cross(q.xyz, to_sun));
	if (COLOR.b > 0.75) s.x = -s.x;
	sun_in = s;
	wn = NORMAL;
}
void fragment() {
	vec4 c = texture(skin, UV);
	vec3 n = normalize(texture(relief, UV).rgb * 2.0 - 1.0);
	float nl = max(COLOR.b > 0.25 && COLOR.b < 0.75 ? dot(normalize(wn), to_sun) * (0.55 + 0.45 * n.z) : dot(n, sun_in), 0.0);      // (0.5: a plain back)
	float clear = day_air(smoothstep(0.25, 0.75, COLOR.a), wp, normalize(wn), CAMERA_POSITION_WORLD);
	vec3 base = c.rgb * c.rgb;
	// (the crags' scan is nearly black with lichen: here they are of the same brown stone as the rest)
	base = mix(base, vec3(0.205, 0.158, 0.113) * pow(dot(base, vec3(0.3, 0.5, 0.2)) / 0.10, 0.62), 0.6) * mix(1.0, 0.62, wet);
	vec3 col = base * (sun_c / to_sun.y * (nl * clear * (0.92 + 0.28 * c.a)) + around(COLOR.rg) * (0.80 + 0.42 * c.a) + sun_c * vec3(0.105, 0.080, 0.054) * (0.9 - 0.6 * wn.y));       // (the last: what the sunlit ground throws up)
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
