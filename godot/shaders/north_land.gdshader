shader_type spatial;
render_mode unshaded, shadows_disabled;
// The plain north of the city down to the Qoradaryo: farmland in long strips, as it is from the air, under the city's own
// sun, sky and air.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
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
	vec3 c = r < 0.28 ? vec3(0.50, 0.44, 0.27) : r < 0.55 ? vec3(0.33, 0.40, 0.17) : r < 0.78 ? vec3(0.43, 0.35, 0.24) : vec3(0.27, 0.36, 0.14);
	c *= 0.86 + 0.28 * h21(cell + 7.3);
	// the rows of the crop and the earth's grain
	float rows = 0.92 + 0.08 * sin(q.y * 3.1416 / 1.6 + r * 6.0);
	float n = texture(noise, wp.xz / 37.0).r * 0.6 + texture(noise, wp.xz / 7.0).r * 0.4;
	c *= rows * (0.78 + 0.44 * n);
	// the ditch and the dirt track round each field
	float edge = min(min(f.x, 1.0 - f.x) * 190.0, min(f.y, 1.0 - f.y) * 62.0);
	c = mix(vec3(0.46, 0.40, 0.31), c, smoothstep(1.0, 2.6, edge));
	c = c * c;
	float lit = max(dot(normalize(wn), to_sun), 0.0);
	vec3 col = c * mix(1.0, 0.62, wet) * (sun_c / to_sun.y * lit + sky_c * 1.15);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
