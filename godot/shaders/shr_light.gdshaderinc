// Shirin's own light: a picture of depth seen from the sun (it stands still) gives sharp shade for ground, fronts and cars alike.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D sun_deep : filter_nearest, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 here = vec3(342.8, -66.0, -6769.3);      // Shirin's zero in the city's world
uniform vec4 s_x;                                     // world -> the sun's picture: across, up, towards the sun
uniform vec4 s_y;
uniform vec4 s_z;
uniform float s_w = 4096.0;
float deep_at(ivec2 p) { vec2 r = texelFetch(sun_deep, p, 0).rg; return (r.r * 65280.0 + r.g * 255.0) / 65535.0; }
float sun_seen(vec3 at, vec3 n, vec3 eye) {
	if (turned >= 1.0) return sun_in_air(at, n, eye);
	vec3 q = at - here + n * 0.35;
	vec3 s = vec3(dot(s_x.xyz, q) + s_x.w, dot(s_y.xyz, q) + s_y.w, dot(s_z.xyz, q) + s_z.w);
	if (any(lessThan(s.xy, vec2(0.002))) || any(greaterThan(s.xy, vec2(0.998)))) return 1.0;
	vec2 p = s.xy * s_w - 0.5;
	ivec2 i = ivec2(floor(p));
	vec2 f = p - vec2(i);
	f = f * f * (3.0 - 2.0 * f);
	float z = s.z + 0.00025;
	vec4 k = vec4(step(deep_at(i), z), step(deep_at(i + ivec2(1, 0)), z), step(deep_at(i + ivec2(0, 1)), z), step(deep_at(i + ivec2(1, 1)), z));
	return day_air(mix(mix(k.x, k.y, f.x), mix(k.z, k.w, f.x), f.y), at, n, eye);
}
float dice(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
// what glass and polished metal see: the sky with its clouds, the towers across the way, trees and paving below
vec3 around(vec3 r, float seed) {
	vec3 sky = sky_of(vec3(r.x, abs(r.y), r.z));
	vec2 c = r.xz / (abs(r.y) + 0.22);
	float cl = texture(noise, c * 0.045 + 0.2).r * 0.62 + texture(noise, c * 0.13).g * 0.38;
	sky = mix(sky, (sun_c * 0.62 + sky_c * 0.75), smoothstep(0.52, 0.76, cl) * smoothstep(0.02, 0.20, r.y) * 0.62);
	float az = atan(r.z, r.x) * 9.0;
	float cell = floor(az * 2.3);
	float tall = 0.05 + 0.20 * dice(vec2(cell, 3.0)) * dice(vec2(cell, 9.0));
	vec3 town = (sun_c * 0.20 + sky_c * 0.42) * (0.55 + 0.5 * dice(vec2(cell, 5.0))) * 0.86;
	float hue_ = dice(vec2(cell, 21.0));
	town *= hue_ < 0.35 ? vec3(1.15, 1.12, 1.05) : hue_ < 0.55 ? vec3(1.05, 0.72, 0.52) : hue_ < 0.75 ? vec3(0.62, 0.86, 1.15) : hue_ < 0.9 ? vec3(1.20, 0.98, 0.66) : vec3(0.66, 0.95, 0.88);
	town *= 0.80 + 0.34 * smoothstep(0.35, 0.65, abs(fract(r.y * 70.0) - 0.5) * 2.0);
	town += vec3(1.0, 0.66, 0.32) * 0.22 * night * step(0.6, dice(vec2(cell * 7.0, 4.0)));
	sky = mix(town, sky, smoothstep(tall - 0.008, tall + 0.008, r.y));
	vec3 low = vec3(0.075, 0.095, 0.045) * (sun_c * 0.5 + sky_c);
	low = mix(low, vec3(0.30, 0.29, 0.27) * (sun_c * 0.6 + sky_c), step(0.55, dice(vec2(floor(az * 1.3), 2.0))) * 0.6);
	return mix(low, sky, smoothstep(-0.02, 0.015, r.y));
}
