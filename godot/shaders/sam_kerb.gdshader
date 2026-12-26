shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_back;
// The cars that stand along Samarkand's kerbs, all of one model in one draw (scripts/kerb.gd). They wear the city's own
// worked-out light: the shade of houses and trees falls over their roofs and bonnets as it falls on the street.
// The alpha of a corner's colour says what it is (as in car_far): 0.5 the paint, 0.25 a red lamp, 0.1 a white lamp,
// 0.75 a glossy part, 1.0 anything else.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D sun_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
// the southern quarter has pictures of its own
uniform sampler2D sun_south : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_south : filter_linear_mipmap, repeat_disable;
uniform vec4 area_south = vec4(-1200.0, 1120.0, 2540.0, 680.0);
vec3 light_at(vec2 s, vec2 p) {                          // the sun at s, the sky and the lamps at p
	vec2 dx = dFdx(p), dy = dFdy(p);
	if (p.y > area_south.y)
		return vec3(textureGrad(sun_south, (s - area_south.xy) / area_south.zw, dx / area_south.zw, dy / area_south.zw).r, textureGrad(amb_south, (p - area_south.xy) / area_south.zw, dx / area_south.zw, dy / area_south.zw).rg);
	return vec3(textureGrad(sun_map, (s - area.xy) / area.zw, dx / area.zw, dy / area.zw).r, textureGrad(amb_map, (p - area.xy) / area.zw, dx / area.zw, dy / area.zw).rg);
}
varying vec3 wp;
varying vec3 nw;
varying vec4 haze;
varying flat vec4 paint;                              // its colour; a: how much of the sun near cars get where the player is
varying flat float low;

void vertex() {
	paint = INSTANCE_CUSTOM;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = mat3(MODEL_MATRIX) * NORMAL;
	low = MODEL_MATRIX[3].y;
	haze = air(wp, CAMERA_POSITION_WORLD);
}

void fragment() {
	float kind = COLOR.a;
	float is_paint = step(0.4, kind) * step(kind, 0.6);
	float glossy = step(0.6, kind) * step(kind, 0.9);
	vec3 base = mix(dec(COLOR.rgb), paint.rgb, is_paint);
	vec3 n = normalize(nw);
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	n = dot(n, v) > 0.0 ? -n : n;
	float h = max(wp.y - low, 0.0);
	vec3 lit = light_at(wp.xz - to_sun.xz / to_sun.y * h, wp.xz);
	float sun = lit.r;
	vec2 a = lit.gb;
	a *= a * 2.0;
	float open = mix(0.30, 1.0, smoothstep(0.05, 0.75, h));          // little light gets under and between the wheels
	vec3 street = (sun_c * sun + sky_c * a.r) * vec3(0.20, 0.19, 0.18);
	vec3 sk = sky_c * a.r;
	vec3 col = base * (sun_c * sun * max(dot(n, to_sun), 0.0) / to_sun.y
		+ open * (sk * (0.62 + 0.38 * n.y) + street * (0.5 - 0.5 * n.y) + lamp_c * a.g * (0.65 + 0.35 * n.y)));
	// the lacquer and the panes show the sky, and the street with its houses below it
	vec3 r = reflect(v, n);
	float f = 1.0 - max(dot(-v, n), 0.0);
	f *= f * f * f * f;
	float shine = max(is_paint * 0.9, glossy);
	vec3 seen_in = mix(street * 1.4 + sk * 0.10, sky_of(r) * min(a.r + 0.25, 1.0), smoothstep(0.02, 0.38, r.y));
	col += seen_in * shine * (0.05 + 0.75 * f);
	float hot = max(dot(r, to_sun), 0.0);
	hot *= hot; hot *= hot; hot *= hot; hot *= hot; hot *= hot;
	col += sun_c * sun * shine * (hot * hot * hot * 2.6 + hot * 0.10);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
