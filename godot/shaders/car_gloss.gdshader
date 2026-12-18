shader_type spatial;
// The clear lacquer on car paint: drawn over the body as a second, added layer. Outdoors it mirrors the city's
// streets (a panorama taken in the game, tools/make_city_pano.py) faintly, mostly at grazing angles like real
// lacquer, dimmed with the daylight. Indoors (garage, showroom, any room) no city shows in it, only a soft room
// glow. Up close the player shows in it as a faint, blurred figure (v70: much less shine than v66).
render_mode blend_add, depth_draw_never, unshaded, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D city_refl : source_color, filter_linear_mipmap, repeat_enable;
uniform float light_k = 1.0;     // daylight: 1 by day, low at night (set by DayNight)
uniform float strength = 1.0;
uniform float outdoor = 1.0;     // 1 when the player is outside, 0 indoors (no city mirrored in a room)
uniform vec3 viewer = vec3(0.0, -1000.0, 0.0);   // the player's feet (far away while driving)

// how much a ray from p along r is blocked by a capsule a..b of radius rad (soft edge), 0 when it passes by
float capsule_hit(vec3 p, vec3 r, vec3 a, vec3 b, float rad) {
	vec3 d2 = b - a;
	vec3 w = p - a;
	float bb = dot(r, d2);
	float c = dot(d2, d2);
	float d = dot(r, w);
	float e = dot(d2, w);
	float den = max(c - bb * bb, 1e-5);
	float s = clamp((e - bb * d) / den, 0.0, 1.0);
	vec3 q = a + s * d2;
	float t = max(dot(q - p, r), 0.0);
	float dist = length(p + t * r - q);
	// blurred like a reflection in curved paint, and only near the car
	return (1.0 - smoothstep(rad * 0.6, rad * 1.6, dist)) * (1.0 - smoothstep(2.0, 4.5, t)) * step(0.05, t);
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 r = reflect(-v, n);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
	vec2 uv = vec2(atan(r.x, -r.z) / 6.2831853 + 0.5, 0.5 - asin(clamp(r.y, -1.0, 1.0)) / 3.1415927);
	vec3 city = textureLod(city_refl, uv, 1.6).rgb;
	// below the horizon the lacquer shows plain dark street, not the painted lines under the camera
	city = mix(city, vec3(0.05), 1.0 - smoothstep(-0.5, -0.05, r.y));
	// Keep shadow detail in the clear coat and compress bright sky reflections.
	city = city * (0.16 + 1.24 * city) / (1.0 + 0.22 * city);
	// indoors: a plain soft room, a little light from the ceiling, dark floor
	vec3 room = mix(vec3(0.02), vec3(0.16), smoothstep(-0.2, 0.6, r.y));
	vec3 c = mix(room, city, outdoor) * fres;
	// the player: legs, body, head; hides what is behind them and shows their own dim colours
	vec3 f = viewer;
	float legs = capsule_hit(wp, r, f + vec3(0.0, 0.15, 0.0), f + vec3(0.0, 0.85, 0.0), 0.16);
	float body = capsule_hit(wp, r, f + vec3(0.0, 0.95, 0.0), f + vec3(0.0, 1.42, 0.0), 0.22);
	float head = capsule_hit(wp, r, f + vec3(0.0, 1.60, 0.0), f + vec3(0.0, 1.66, 0.0), 0.12);
	float hit = max(legs, max(body, head));
	vec3 me = vec3(0.12, 0.16, 0.28) * legs;
	me = mix(me, vec3(0.24), body);
	me = mix(me, vec3(0.55, 0.40, 0.30), head);
	c = c * (1.0 - hit * 0.9) + me * 0.5;
	ALBEDO = c * strength * light_k;
}
