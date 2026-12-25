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
uniform float ka = 0.6668;
uniform float kg = 0.41654;
uniform float town = 1000.0;                          // 0 on the road that begins at the city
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
	vec4 g = texture(ground, UV2);
	vec4 l = texture(light_map, UV2);
	g.a = kept(g.a);
	float gr = clamp(g.a * 2.0 - 1.0, 0.0, 1.0);
	float paint = g.a < 0.5 ? g.a * 2.083 : 0.0;
	vec3 base = g.rgb * g.rgb;
	// grey asphalt, not the brown of the evening film; where the road leaves the city it is as light as the street
	float street = 1.0 - smoothstep(8.0, 95.0, UV.x + town);
	float y = dot(base, vec3(0.3, 0.5, 0.2));
	base = mix(base, vec3(1.04, 1.0, 0.94) * y * mix(1.35, 2.0, street), (1.0 - gr) * mix(0.75, 1.0, street));
	vec3 d = mix(texture(asphalt, UV * ka).rgb, texture(gravel, UV * kg).rgb, gr);
	base *= mix(d.r * 2.0, 0.45 + 1.1 * d.r, gr);
	float px = fwidth(UV.y);
	float o = abs(UV.y);
	float soft = max(px, 0.008);
	float ln = clamp((0.066 - abs(o - 3.42)) / soft + 0.5, 0.0, 1.0) * min(1.0, 0.132 / soft);
	ln = max(ln, clamp((0.056 - abs(o - 0.11)) / soft + 0.5, 0.0, 1.0) * min(1.0, 0.112 / soft));
	base = mix(base, vec3(0.60, 0.58, 0.53) * (0.55 + 0.45 * d.r * 2.0), ln * paint);
	vec2 n = (d.gb * 2.0 - 1.0) * vec2(1.0, -1.0) * mix(1.0, 0.42, gr);
	vec3 nt = vec3(n, sqrt(max(1.0 - dot(n, n), 0.05)));
	float nl = max(dot(nt, sun_ts), 0.0);
	vec3 cs = car_shade(wp);
	float sun = kept(l.a) * cs.x;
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
