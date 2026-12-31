shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
// The shadows of the houses round the city, laid on the ground.
#include "res://shaders/sam_air.gdshaderinc"
varying float dark;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - wp;
	float d = length(to);
	VERTEX += to / d * min(0.6 + 0.024 * d, 0.5 * d);
	float s = dot(sky_c, vec3(0.3, 0.6, 0.1));
	float k = s / (s + dot(sun_c, vec3(0.3, 0.6, 0.1)) + 0.0001);        // what is left of the light without the sun
	dark = (1.0 - turned) * (1.0 - pow(max(k, 0.0001), 0.4545)) * air(wp, CAMERA_POSITION_WORLD).a;
}
void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = dark;
}
