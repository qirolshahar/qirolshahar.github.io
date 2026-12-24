shader_type spatial;
render_mode unshaded, shadows_disabled;
// The mountain road: worn asphalt, gravel past its broken edge, painted lines, the baked shade of the rocks and posts,
// and the long evening shadows of the cars.
#include "res://shaders/mtn_air.gdshaderinc"
uniform sampler2D ground : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D light_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D asphalt : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sky : filter_linear_mipmap, repeat_enable;
uniform float ka = 0.6668;
uniform float kg = 0.41654;
uniform float exposure_sky = 1.0;
uniform int cars = 0;
uniform mat4 car_in[4];
uniform float lamps = 0.0;                            // the cars' headlights on the road
uniform vec4 car_box[4];                              // half width, half length, height, how far its underside is up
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
	haze = air(wp, CAMERA_POSITION_WORLD, 5200.0);
}

vec3 car_shade(vec3 p) {                              // how much sun, how much sky the cars leave here
	float sun = 1.0;
	float sk = 1.0;
	float beam = 0.0;
	for (int i = 0; i < cars; i++) {
		vec3 q = (car_in[i] * vec4(p, 1.0)).xyz;
		vec4 b = car_box[i];
		vec2 e = max(abs(q.xz) - b.xy, 0.0);
		float near = dot(e, e);
		float deep = clamp(min(b.x - abs(q.x), b.y - abs(q.z)) / 0.4, 0.0, 1.0);
		sk *= 1.0 - exp(-near * 7.0) * (0.58 + 0.38 * deep);
		float ahead = q.z - b.y + 0.3;
		if (ahead > 0.0 && ahead < 60.0) {                                   // two dipped beams, cut off in front, wider with the way
			float wide = 0.55 + ahead * 0.16;
			float l = (abs(q.x) - b.x * 0.72) / wide;
			beam += exp(-l * l) * smoothstep(0.6, 6.5, ahead) * exp(-ahead / 15.0);
		}
		if (near < 900.0) {
			vec3 d = mat3(car_in[i]) * to_sun;
			vec3 inv = 1.0 / (d + vec3(1e-5));
			// the body, then the cabin
			vec3 lo = vec3(-b.x, b.w, -b.y), hi = vec3(b.x, b.z * 0.62, b.y);
			vec3 t0 = (lo - q) * inv, t1 = (hi - q) * inv;
			vec3 a = min(t0, t1), c = max(t0, t1);
			float n = max(max(a.x, a.y), max(a.z, 0.0)), f = min(c.x, min(c.y, c.z));
			float s = smoothstep(0.0, 0.10 + 0.05 * n, f - n);
			lo = vec3(-b.x * 0.80, b.z * 0.5, -b.y * 0.62); hi = vec3(b.x * 0.80, b.z, b.y * 0.38);
			t0 = (lo - q) * inv; t1 = (hi - q) * inv;
			a = min(t0, t1); c = max(t0, t1);
			n = max(max(a.x, a.y), max(a.z, 0.0)); f = min(c.x, min(c.y, c.z));
			s = max(s, smoothstep(0.0, 0.14 + 0.05 * n, f - n));
			sun *= 1.0 - s;
		}
	}
	return vec3(sun, sk, beam);
}

vec3 sky_at(vec3 d) {
	vec2 uv = vec2(0.5 + atan(d.z, d.x) / TAU, 0.5 - asin(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 e = textureLod(sky, uv, 5.0).rgb;
	return (exp2(e * 10.4929) - 1.0) / 60.0;
}

void fragment() {
	vec4 g = texture(ground, UV2);
	vec4 l = texture(light_map, UV2);
	float gr = clamp(g.a * 2.0 - 1.0, 0.0, 1.0);
	float paint = g.a < 0.5 ? g.a * 2.083 : 0.0;
	vec3 base = g.rgb * g.rgb;
	vec3 d = mix(texture(asphalt, UV * ka).rgb, texture(gravel, UV * kg).rgb, gr);
	base *= mix(d.r * 2.0, 0.45 + 1.1 * d.r, gr);
	float px = fwidth(UV.y);
	float o = abs(UV.y);
	float soft = max(px, 0.008);
	float ln = clamp((0.066 - abs(o - 3.42)) / soft + 0.5, 0.0, 1.0) * min(1.0, 0.132 / soft);
	ln = max(ln, clamp((0.056 - abs(o - 0.11)) / soft + 0.5, 0.0, 1.0) * min(1.0, 0.112 / soft));
	base = mix(base, vec3(0.60, 0.58, 0.53) * (0.55 + 0.45 * d.r * 2.0), ln * paint);
	vec2 n = (d.gb * 2.0 - 1.0) * vec2(1.0, -1.0) * mix(1.0, 0.42, gr);
	float far = smoothstep(0.002, 0.05, length(fwidth(UV)));
	vec3 nt = vec3(n, sqrt(max(1.0 - dot(n, n), 0.05)));
	float bump = mix(0.012, mix(0.07, 0.24, gr), far);
	float nl = lit(dot(nt, sun_ts), bump);
	vec3 cs = car_shade(wp);
	float sun = l.a * cs.x;
	vec3 amb = l.rgb * l.rgb * cs.y;
	vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 v = vec3(dot(look, tx), dot(look, rx), dot(look, nx));
	// a low sun on old asphalt: a broad sheen towards the light
	float rough = mix(0.62, 0.9, gr);
	float a2 = rough * rough * rough * rough;
	vec3 h = normalize(v + sun_ts);
	float nh = max(dot(nt, h), 0.0), nv = max(dot(nt, v), 0.03), vh = max(dot(v, h), 0.0);
	float dd = nh * nh * (a2 - 1.0) + 1.0;
	float vis = 0.5 / (nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2) + 0.02);
	float fr = 0.028 + 0.972 * pow(1.0 - vh, 5.0);
	float sheen = a2 / (dd * dd) * vis * fr * nl;
	float fs = (0.058 + 0.045 * pow(1.0 - max(v.z, 0.0), 5.0)) * (1.0 - 0.8 * gr);
	vec3 up = reflect(-look, nx);
	vec3 mir = sky_at(normalize(vec3(up.x, max(up.y, 0.0) + 0.28, up.z))) * (dot(amb, vec3(0.33)) * 5.0);
	vec3 col = base * (SUN_L * (sun * nl) + amb + vec3(1.0, 0.93, 0.80) * (cs.z * lamps * 3.2)) + SUN_L * (sun * min(sheen, 1.5)) + mir * fs;
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
