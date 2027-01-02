shader_type spatial;
render_mode unshaded, shadows_disabled;
// The roads up on the mountain: worn asphalt, gravel past its broken edge, painted lines, the shade of the rocks and
// posts worked out in Blender for the city's own sun, and the shade and headlights of the nearest cars.
#include "res://shaders/hill_air.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2D ground : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D light_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D asphalt : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray stone : filter_linear_mipmap_anisotropic, repeat_enable;       // (hill_stone: earth with pebbles, loose stone)
uniform float ka = 0.6668;
uniform float kg = 0.41654;
uniform float town = 1000.0;                          // 0 on the road that begins at the city
uniform bool taper = false;                           // the piece where the town's wide road narrows to this one (COLOR.b: gravel, COLOR.a: where its edge line runs)
varying vec3 wp;
varying vec3 sun_ts;
varying vec3 tx;
varying vec3 rx;
varying vec3 nx;
varying vec4 haze;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 h = COLOR.rg * 2.0 - 1.0;
	nx = NORMAL;
	tx = normalize(vec3(h.x, 0.0, -h.y));
	rx = normalize(cross(tx, nx));
	tx = cross(nx, rx);
	sun_ts = vec3(dot(to_sun, tx), dot(to_sun, rx), dot(to_sun, nx));
	haze = air(wp, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec4 g = texture(ground, UV2, taper ? 3.5 : 0.0);
	vec4 l = texture(light_map, UV2, taper ? 3.5 : 0.0);
	g.a = kept(g.a);
	if (taper) { g.a = mix(0.44, 1.0, smoothstep(0.35, 0.65, COLOR.b + (texture(gravel, wp.xz / 9.0).r - 0.5) * 0.6)); l.a = 1.0; }
	float gr = clamp(g.a * 2.0 - 1.0, 0.0, 1.0);
	float paint = g.a < 0.5 ? g.a * 2.083 : 0.0;
	vec3 base = g.rgb * g.rgb;
	// grey asphalt, not the brown of the evening film; where the road leaves the city it is as light as the street
	float street = 1.0 - smoothstep(8.0, 95.0, UV.x + town);
	float y = dot(base, vec3(0.3, 0.5, 0.2));
	base = mix(base, vec3(1.04, 1.0, 0.94) * y * mix(1.8, 2.0, street), (1.0 - gr) * mix(0.75, 1.0, street));
	vec3 d = mix(texture(asphalt, UV * ka).rgb, texture(gravel, UV * kg).rgb, gr);
	// a finer grain on the asphalt close by
	float fine = texture(asphalt, wp.xz / 0.43).r * 2.0;
	vec3 tar = base * (d.r * 2.0) * mix(1.0, fine, 0.55 * (1.0 - smoothstep(4.0, 22.0, distance(wp, CAMERA_POSITION_WORLD))));
	// the shoulder: the same pebbly earth as the slopes beside it
	if (gr > 0.0) {
		vec3 a = texture(stone, vec3(wp.xz / 2.3, 0.0)).rgb;
		vec3 b = texture(stone, vec3(wp.zx / 2.9, 1.0)).rgb;
		vec3 soil = mix(vec3(0.205, 0.158, 0.100) * a * a, vec3(0.200, 0.168, 0.125) * b * b, 0.55) * 4.0;
		tar = mix(tar, soil * clamp(0.35 + y * 4.6, 0.55, 1.35), gr);
	}
	if (taper) tar *= mix(vec3(1.0), vec3(0.56, 0.66, 0.84), smoothstep(3.42, 12.9, COLOR.a * 16.0) * (1.0 - gr));      // (the town's tar is bluer)
	base = tar;
	float px = fwidth(UV.y);
	float o = abs(UV.y);
	float soft = max(px, 0.008);
	float ln = clamp((0.066 - abs(o - (taper ? COLOR.a * 16.0 : 3.42))) / soft + 0.5, 0.0, 1.0) * min(1.0, 0.132 / soft);
	ln = max(ln, clamp((0.056 - abs(o - 0.11)) / soft + 0.5, 0.0, 1.0) * min(1.0, 0.112 / soft));
	base = mix(base, vec3(0.60, 0.58, 0.53) * (0.55 + 0.45 * d.r * 2.0), ln * paint);
	vec2 n = (d.gb * 2.0 - 1.0) * vec2(1.0, -1.0) * mix(1.0, 0.42, gr);
	vec3 nt = vec3(n, sqrt(max(1.0 - dot(n, n), 0.05)));
	float nl = max(dot(nt, sun_ts), 0.0);
	vec3 cs = car_shade(wp);
	float sun = day_ground(kept(l.a), wp, CAMERA_POSITION_WORLD) * cs.x;
	vec3 amb = around(l.rg) * cs.y;
	base *= mix(1.0, 0.52, wet);
	vec3 white = sun_c / to_sun.y;
	vec3 col = base * (white * (sun * nl) + amb + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps));
	vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
	float gl = max(0.035, wet * 0.16) * (1.0 - 0.8 * gr);
	vec3 up = normalize(nx + tx * n.x * 0.3 + rx * n.y * 0.3);
	float fr = gl * (0.10 + 0.90 * pow(1.0 - max(dot(look, up), 0.0), 4.0));
	col = mix(col, sky_of(reflect(-look, up)) * l.r * l.r, min(fr, 0.8));
	col += sun_c * (sun * gl * 1.3 * pow(max(dot(normalize(look + to_sun), up), 0.0), 90.0));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
