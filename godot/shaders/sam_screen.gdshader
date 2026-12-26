shader_type spatial;
render_mode unshaded, shadows_disabled;
// A big advertising screen: a wall of small lamps that shine by day and by night. Close up the lamps show one by one.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D picture : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 lamps = vec2(640.0, 360.0);
varying vec4 haze;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec2 c = UV * lamps;
	float near = clamp(1.0 - 1.6 * max(fwidth(c.x), fwidth(c.y)), 0.0, 1.0);
	vec2 at = mix(UV, (floor(c) + 0.5) / lamps, step(0.001, near) * near);
	vec3 p = dec(textureGrad(picture, at, dFdx(UV), dFdy(UV)).rgb);
	vec2 q = fract(c) - 0.5;
	float dot_ = smoothstep(0.52, 0.20, length(q));
	p *= mix(1.0, dot_ * 1.75, near * 0.8);
	vec3 col = p * mix(1.12, 0.92, night) + vec3(0.012) * sky_c * (1.0 - night);
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
