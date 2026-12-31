shader_type spatial;
render_mode unshaded, shadows_disabled;
// The plain north of the city down to the Qoradaryo: farmland in long strips, as it is from the air, under the city's own
// sun, sky and air.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/shr_bridge.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray stuff : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float angle = -0.38;
varying vec3 wp;
varying vec3 wn;
varying vec4 haze;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec2 q = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * wp.xz;
	vec2 cell = floor(q / vec2(190.0, 62.0));
	float r = h21(cell);
	vec2 f = fract(q / vec2(190.0, 62.0));
	// wheat stubble, young cotton, ploughed earth, lucerne
	vec3 c = r < 0.28 ? vec3(0.50, 0.45, 0.32) : r < 0.55 ? vec3(0.375, 0.370, 0.255) : r < 0.78 ? vec3(0.405, 0.350, 0.270) : vec3(0.305, 0.325, 0.195);
	c *= 0.86 + 0.28 * h21(cell + 7.3);
	// the rows of the crop and the earth's grain
	float rows = 0.965 + 0.035 * sin(q.y * 3.1416 / 1.6 + r * 6.0) * (1.0 - smoothstep(0.15, 0.5, fwidth(q.y)));
	float n = texture(noise, wp.xz / 37.0).r * 0.6 + texture(noise, wp.xz / 7.0).r * 0.4;
	n = mix(n, texture(noise, wp.xz / 211.0).r, 0.35);
	c *= rows * (0.62 + 0.76 * n);
	// the ditch and the dirt track round each field
	float edge = min(min(f.x, 1.0 - f.x) * 190.0, min(f.y, 1.0 - f.y) * 62.0);
	c = mix(vec3(0.46, 0.40, 0.31), c, smoothstep(1.0, 2.6, edge));
	c = c * c;
	// the river's edge: wet gravel, washed pebbles and sand, then grass and reed before the fields begin
	vec2 br = on_bridge(wp);
	float w = from_water(br);
	if (w < 39.0) {
		float a = texture(noise, wp.xz * 0.0113).r;
		float b = texture(noise, wp.zx * 0.047 + 0.3).g;
		vec3 peb = mix(dec(texture(stuff, vec3(wp.xz / 1.8, 6.0)).rgb), dec(texture(stuff, vec3(wp.zx / 5.1 + 0.2, 6.0)).rgb), 0.35);
		vec3 snd = dec(texture(stuff, vec3(wp.xz / 2.3, 8.0)).rgb);
		vec3 bank = mix(peb, snd, smoothstep(0.40, 0.60, a * 0.6 + b * 0.4)) * (0.72 + 0.56 * a) * (0.84 + 0.32 * b);
		bank *= mix(0.42, 1.0, smoothstep(0.3, 2.6, w + (b - 0.5) * 3.0));
		vec3 green = mix(vec3(0.085, 0.115, 0.040), vec3(0.165, 0.175, 0.075), b) * (0.55 + 0.9 * n);
		float g = smoothstep(5.0, 13.0, w + (a - 0.5) * 22.0 + (b - 0.5) * 9.0);
		c = mix(mix(bank, green, g), c, smoothstep(24.0, 38.0, w + (a - 0.5) * 16.0 * smoothstep(39.0, 30.0, w)));
	}
	float lit = max(dot(normalize(wn), to_sun), 0.0);
	vec2 under = beneath(br);
	vec3 col = c * mix(1.0, 0.62, wet) * (sun_c / to_sun.y * lit * day_ground(1.0, wp, CAMERA_POSITION_WORLD) * under.r + sky_c * 1.15 * under.g);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
