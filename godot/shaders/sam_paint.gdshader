shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never;
// The lines on the streets: worn paint, white and yellow.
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
	// 255 white, 0 yellow, 128 where the wheels run, 64 a new patch, 190 an old pale one, 32 a manhole
	int c = int(COLOR.r * 255.0 + 0.5);
	bool line = c > 220 || c < 12;
	vec3 base = c > 220 ? vec3(0.60, 0.60, 0.57) : c < 12 ? vec3(0.62, 0.36, 0.035) : c > 170 ? vec3(0.185, 0.175, 0.160) : c > 100 ? vec3(0.052, 0.054, 0.058) : c > 48 ? vec3(0.064, 0.063, 0.063) : vec3(0.085, 0.080, 0.075);
	float f = texture(noise, wp.xz * 2.7).r;
	base *= mix(1.0, 0.6, wet) * (0.75 + 0.4 * n) * (line ? 1.0 : 0.78 + 0.44 * f);
	if (c > 12 && c < 48) base *= 0.55 + 0.75 * step(0.5, fract(wp.x * 9.0)) * step(0.5, fract(wp.z * 9.0));
	vec3 col = base * (sun_c * (sun * cs.x) + (sky_c * a.r + thrown()) * cs.y + lamp_c * a.g + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
	float fade = 1.0 - smoothstep(130.0, 170.0, distance(wp, CAMERA_POSITION_WORLD));
	float al = line ? smoothstep(0.30, 0.46, n) * 0.92 : c > 170 ? 0.72 : c > 100 ? 0.55 * sin(clamp(UV.y / 0.72, 0.0, 1.0) * 3.14159) * smoothstep(0.25, 0.75, n) : c > 48 ? 0.50 + 0.36 * smoothstep(0.35, 0.65, n) : 0.95;
	ALPHA = al * fade;
}
