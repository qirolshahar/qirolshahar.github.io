shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never;
// The lines on the streets: worn paint, white and yellow. And the dust along their kerbs.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2D sun_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
varying vec3 wp;
varying vec4 haze;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - wp;
	VERTEX += to / max(length(to), 0.01) * min(0.0022 * length(to), 0.4);      // lifted off the asphalt towards the eye
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	float n = texture(noise, wp.xz * 0.9).r * 0.55 + texture(noise, wp.zx * 0.13).r * 0.45;
	vec2 m = (wp.xz - area.xy) / area.zw;
	float sun = day_ground(texture(sun_map, m).r, wp, CAMERA_POSITION_WORLD);
	vec2 a = texture(amb_map, m).rg;
	a *= a * 2.0;
	a.r = corner(a.r);
	vec3 cs = distance(wp, CAMERA_POSITION_WORLD) < 140.0 ? car_shade(wp) : vec3(1.0, 1.0, 0.0);
	// 255 white, 0 yellow, 128 where the wheels run, 64 a new patch, 190 an old pale one, 32 a manhole, 88 the foot of a kerb (UV.y: metres from it)
	int c = int(COLOR.r * 255.0 + 0.5);
	bool line = c > 220 || c < 12;
	vec3 base = c > 220 ? vec3(0.60, 0.60, 0.57) : c < 12 ? vec3(0.62, 0.36, 0.035) : c > 170 ? vec3(0.185, 0.175, 0.160) : c > 100 ? vec3(0.052, 0.054, 0.058) : c > 48 ? vec3(0.064, 0.063, 0.063) : vec3(0.085, 0.080, 0.075);
	float f = texture(noise, wp.xz * 2.7).r;
	base *= mix(1.0, 0.6, wet) * (0.75 + 0.4 * n) * (line ? 1.0 : 0.78 + 0.44 * f);
	float dust = 0.0;
	if (c > 80 && c < 96) {
		// what wind and wheels leave there: a pale drift of sand, now wide, now gone, a dark line in the corner, dry leaves here and there
		float wide = texture(noise, wp.xz * 0.037 + 0.3).r;
		float reach = 0.16 + 1.05 * smoothstep(0.25, 0.80, wide);
		float near_ = clamp(1.0 - UV.y / min(reach, 0.95), 0.0, 1.0);
		dust = smoothstep(0.0, 0.75, near_ * (0.55 + 0.9 * f)) * (0.35 + 0.60 * smoothstep(0.2, 0.7, n));
		base = vec3(0.262, 0.232, 0.184) * mix(1.0, 0.6, wet) * (0.72 + 0.40 * n) * (0.86 + 0.28 * f);
		float leaf = smoothstep(0.69, 0.73, texture(noise, wp.zx * 2.1 + 0.4).g) * step(UV.y, 0.55) * step(0.38, wide);
		base = mix(base, mix(vec3(0.20, 0.115, 0.030), vec3(0.105, 0.060, 0.028), n), leaf * 0.85);
		dust = max(dust, leaf * 0.85);
		float corner_ = 1.0 - smoothstep(0.010, 0.045, UV.y);
		base *= 1.0 - 0.55 * corner_;
		dust = max(dust, corner_ * 0.75);
		float seam = COLOR.g * 2.55;                      // (where the asphalt ends short of the stones)
		if (seam > 0.03) dust = max(dust, 1.0 - smoothstep(seam, seam + 0.10, UV.y));
	}
	if (c > 12 && c < 48) base *= 0.55 + 0.75 * step(0.5, fract(wp.x * 9.0)) * step(0.5, fract(wp.z * 9.0));
	vec3 col = base * (sun_c * (sun * cs.x) + (sky_c * a.r + thrown()) * cs.y + lamp_c * a.g + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
	float fade = 1.0 - smoothstep(130.0, 170.0, distance(wp, CAMERA_POSITION_WORLD));
	float al = line ? smoothstep(0.30, 0.46, n) * 0.92 : c > 170 ? 0.72 : c > 100 ? 0.55 * sin(clamp(UV.y / 0.72, 0.0, 1.0) * 3.14159) * smoothstep(0.25, 0.75, n) : c > 48 ? 0.50 + 0.36 * smoothstep(0.35, 0.65, n) : 0.95;
	if (c > 80 && c < 96) al = dust;
	ALPHA = al * fade;
}
