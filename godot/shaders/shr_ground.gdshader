shader_type spatial;
render_mode unshaded, shadows_disabled;
// Shirin's ground by kinds: 0 lawn 1 pale paving 2 grey paving 3 asphalt 4 white line 5 yellow line 6 plaza 7 shrubs 8 kerb. UV: metres.
#include "res://shaders/shr_light.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D amb : filter_linear, repeat_disable;
uniform vec4 amb_area;
uniform vec3 to_u;
uniform vec3 to_v;
varying vec3 wp;
varying vec4 haze;
varying flat float kind;
void vertex() {
	kind = floor(UV2.x);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
	// paint lies a hair above the asphalt and must not flicker into it from afar
	if (kind == 4.0 || kind == 5.0) {
		vec3 to = CAMERA_POSITION_WORLD - wp;
		VERTEX += to / length(to) * min(length(to) * 0.0035, 1.2);
	}
}
vec3 pic(vec2 p, float layer, float size) { return dec(texture(tex, vec3(p / size, layer)).rgb); }
void fragment() {
	vec2 q = wp.xz - here.xz;
	vec2 uv = vec2(dot(to_u.xy, q) + to_u.z, dot(to_v.xy, q) + to_v.z);
	float dist = distance(wp, CAMERA_POSITION_WORLD);
	float big = texture(noise, uv * 0.0061).r - 0.5;
	float mid = texture(noise, uv * 0.043).g - 0.5;
	float fine = texture(noise, uv * 0.31).b - 0.5;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 base;
	float w = max(fwidth(uv.x), fwidth(uv.y));
	if (kind == 0.0) {
		vec3 g = mix(pic(uv, 7.0, 3.1), pic(uv.yx + 1.7, 7.0, 7.3), 0.45);
		float l = dot(g, vec3(0.3, 0.6, 0.1));
		base = mix(vec3(l), g, 0.72) * vec3(0.62, 0.80, 0.62) * (1.0 + 0.75 * big + 0.45 * mid);
		base *= 1.0 + 0.10 * sign(sin(uv.x * 6.2832 / 4.2 + uv.y * 0.6)) * smoothstep(1.2, 0.2, w);     // the mower's lanes
	} else if (kind == 7.0) {
		base = mix(vec3(0.050, 0.095, 0.026), vec3(0.130, 0.185, 0.045), clamp(fine * 1.8 + 0.5, 0.0, 1.0));
		base = mix(base, mix(vec3(0.33, 0.07, 0.10), vec3(0.42, 0.24, 0.05), step(0.0, mid)), smoothstep(0.20, 0.34, fine) * step(0.02, big) * 0.8);
	} else if (kind == 1.0 || kind == 6.0) {
		vec2 c = kind == 1.0 ? vec2(0.9, 0.45) : vec2(0.6);
		vec2 r = vec2(uv.x + 0.45 * mod(floor(uv.y / c.y), 2.0), uv.y);
		vec2 f = abs(fract(r / c) - 0.5) * c;
		float seam = max(clamp((f.x - c.x * 0.5 + 0.006) / w + 0.5, 0.0, 1.0), clamp((f.y - c.y * 0.5 + 0.006) / w + 0.5, 0.0, 1.0)) * smoothstep(0.25, 0.04, w);
		base = (kind == 1.0 ? vec3(0.50, 0.485, 0.455) : vec3(0.56, 0.53, 0.47)) * (0.93 + 0.14 * dice(floor(r / c)) * smoothstep(0.5, 0.1, w)) * (1.0 + 0.30 * big + 0.30 * mid + 0.22 * fine);
		base *= 1.0 - 0.45 * seam;
	} else if (kind == 2.0) {
		vec3 g = pic(uv, 13.0, 2.4);
		float l = dot(g, vec3(0.33));
		base = vec3(l) * vec3(1.42, 1.41, 1.42) * (1.0 + 0.35 * big + 0.30 * mid);
		base *= mix(1.0, 0.80, step(0.86, fract(uv.y / 7.2)) * smoothstep(1.5, 0.4, w));
	} else if (kind == 3.0) {
		vec3 g = mix(pic(uv, 5.0, 3.6), pic(uv.yx, 0.0, 5.3), 0.4);
		base = vec3(dot(g, vec3(0.33))) * vec3(0.78, 0.79, 0.82) * (1.0 + 0.40 * big + 0.35 * mid);
	} else if (kind == 4.0 || kind == 5.0) {
		base = (kind == 4.0 ? vec3(0.60, 0.60, 0.58) : vec3(0.62, 0.40, 0.045)) * (0.86 + 0.5 * mid) * (1.0 - 0.35 * smoothstep(0.15, 0.4, fine));
	} else {
		base = vec3(0.40, 0.395, 0.375) * (1.0 + 0.35 * big + 0.4 * mid + 0.3 * fine);
		float along = dot(uv, vec2(abs(n.z) + 0.5 * n.y, abs(n.x) + 0.5 * n.y));
		base *= 1.0 - 0.35 * clamp((0.012 - abs(fract(along) - 0.5)) / w + 0.5, 0.0, 1.0) * smoothstep(0.3, 0.05, w);
	}
	vec2 a = texture(amb, (uv - amb_area.xy) / amb_area.zw).rg;
	float lam = max(dot(n, to_sun), 0.0) / to_sun.y;
	float s = sun_seen(wp, n);
	vec3 under = car_shade(wp);
	vec3 col = base * (sun_c * lam * s * under.x + sky_c * (a.r * 0.62 + 0.38) * under.y + lamp_c * a.g * 1.6 + under.z * vec3(1.0, 0.93, 0.80));
	if (wet > 0.0 && n.y > 0.6) col *= mix(1.0, 0.55, wet * step(0.5, kind));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
