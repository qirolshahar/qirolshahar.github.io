shader_type spatial;
// The clear lacquer on car paint: drawn over the body as a second, added layer. It mirrors the city's streets
// (a panorama taken in the game, tools/make_city_pano.py), strongest at grazing angles like real lacquer, and is
// dimmed with the daylight. The light renderer's own sky reflections are too soft to show the street in paint.
render_mode blend_add, depth_draw_never, unshaded, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D city_refl : source_color, filter_linear_mipmap, repeat_enable;
uniform float light_k = 1.0;     // daylight: 1 by day, low at night (set by DayNight)
uniform float strength = 1.0;

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v, n);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fres = 0.16 + 0.84 * pow(1.0 - ndv, 4.0);
	vec2 uv = vec2(atan(r.x, -r.z) / 6.2831853 + 0.5, 0.5 - asin(clamp(r.y, -1.0, 1.0)) / 3.1415927);
	vec3 c = textureLod(city_refl, uv, 0.8).rgb;
	// below the horizon the lacquer shows plain dark street, not the painted lines under the camera
	c = mix(c, vec3(0.05), smoothstep(-0.05, -0.5, r.y));
	ALBEDO = c * c * 2.2 * fres * strength * light_k;
}
