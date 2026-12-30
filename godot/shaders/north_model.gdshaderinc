// Shirin's own buildings, streets, bridge and trees under the city's own sun, sky, street lamps and air: the model's
// colours and pictures, lit as the city is lit (and so dark at night, with its windows alight), glass mirroring the sky.
#include "res://shaders/sam_air.gdshaderinc"
uniform vec4 base : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform float metal = 0.0;
uniform float rough = 0.6;
uniform float glassy = 0.0;                     // the towers' glass fronts: their dark panes light up at night
uniform float glow = 0.0;                       // lamps of the model's own: alight at night
uniform float ground_y = -63.5;                 // Shirin's streets: the street lamps light what is near them
varying vec3 wp;
varying vec3 wn;
varying vec4 haze;
float hh(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
uniform float lod_near = 0.0;                   // a tree of many: drawn only between these distances from the eye
uniform float lod_far = 1e9;
void vertex() {
	float dd = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (dd < lod_near || dd > lod_far) {
		VERTEX = vec3(0.0);
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	haze = air(wp, CAMERA_POSITION_WORLD);
}
vec3 shade(vec3 c, vec3 n, vec3 eye) {
	float lit = max(dot(n, to_sun), 0.0);
	vec3 col = c * mix(1.0, 0.7, wet) * (sun_c / max(to_sun.y, 0.15) * lit * 0.74 + sky_c * (0.42 + 0.4 * n.y) + lamp_c * 0.12 * clamp(1.0 - (wp.y - ground_y) / 9.0, 0.0, 1.0) * (0.35 + 0.65 * max(n.y, 0.0)));
	if (metal > 0.25 || glassy > 0.5) {
		vec3 r = reflect(eye, n);
		r.y = abs(r.y) * 0.8 + 0.05;
		float f = 0.04 + 0.96 * pow(1.0 - max(dot(-eye, n), 0.0), 5.0);
		float k = glassy > 0.5 ? clamp(0.3 + 0.6 * f, 0.0, 0.8) : clamp(metal * (1.0 - rough) * 0.75 + f * 0.5, 0.0, 0.85);
		// glass mirrors the sky darker than the sky is (its own tint under it), as real curtain walls do
		col = mix(col, sky_of(r) * (glassy > 0.5 ? (0.14 + 0.5 * f) * vec3(0.55, 0.78, 0.92) : vec3(1.0)) * (1.0 - night * 0.8), k);
	}
	return col;
}
