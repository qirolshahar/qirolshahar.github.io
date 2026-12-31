shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Shirin's cars and people as seen from afar: plain shapes under the district's own light. UV.x: which part.
#include "res://shaders/shr_light.gdshaderinc"
uniform bool folk = false;
varying vec4 haze;
varying vec3 li;
varying vec3 nw;
varying vec3 wp;
varying flat vec3 paint;
varying flat float part;
void vertex() {
	part = floor(UV.x + 0.5);
	paint = COLOR.rgb;
	if (folk) {
		vec3 o = MODEL_MATRIX[3].xyz;
		vec3 go = vec3(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.y);
		float len = max(length(go), 1.0);
		float size = length(MODEL_MATRIX[1].xyz);
		float pace = 1.15 + 0.35 * MODEL_MATRIX[0].y;
		float walked = TIME * pace + INSTANCE_CUSTOM.w * 2.0 * len;
		float q = mod(walked, 2.0 * len);
		float way = q > len ? -1.0 : 1.0;
		vec3 at = o + go * ((q > len ? 2.0 * len - q : q) / len);
		vec3 f = normalize(vec3(go.x, 0.0, go.z)) * way;
		vec3 r = vec3(-f.z, 0.0, f.x);
		vec3 v = VERTEX * size;
		float beat = sin(walked * 4.6) * (part == 1.0 || part == 5.0 ? 1.0 : part == 2.0 || part == 4.0 ? -1.0 : 0.0);
		float hang = part > 3.5 ? 1.42 : 0.86;
		v.z += beat * 0.42 * max(hang * size - v.y, 0.0) * (part > 3.5 ? 0.6 : 1.0);
		v.y += 0.03 * abs(cos(walked * 4.6));
		wp = at + r * (v.x + MODEL_MATRIX[0].z) + f * v.z + vec3(0.0, v.y, 0.0);
		nw = r * NORMAL.x + f * NORMAL.z + vec3(0.0, NORMAL.y, 0.0);
		float d = distance(at, CAMERA_POSITION_WORLD);
		if (d < 46.0 || d > 620.0) wp = vec3(0.0, -400.0, 0.0);      // near by the city's own people walk
		float pick = fract(MODEL_MATRIX[0].y * 7.7 + INSTANCE_CUSTOM.w);
		vec3 skin = mix(vec3(0.42, 0.24, 0.15), vec3(0.30, 0.16, 0.10), pick);
		paint = part == 3.0 ? (VERTEX.y > 1.66 || NORMAL.z < -0.5 ? vec3(0.025, 0.018, 0.014) : skin) : part == 1.0 || part == 2.0 ? mix(vec3(0.030, 0.034, 0.050), vec3(0.16, 0.13, 0.10), step(0.6, pick)) : paint;
	} else {
		wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		nw = normalize(mat3(MODEL_MATRIX) * NORMAL + vec3(0.0, 1e-5, 0.0));
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	if (length(MODEL_MATRIX[1].xyz) < 0.01) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	else POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	float s = sun_seen(wp, vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD);
	li = sun_c * max(dot(nw, to_sun), 0.0) / to_sun.y * s * 0.9 + sky_c * (0.55 + 0.45 * nw.y) + sun_c * 0.10 * (0.5 - 0.5 * nw.y) + lamp_c * 0.35;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 base = paint;
	vec3 glow = vec3(0.0);
	if (!folk) {
		if (part == 1.0) {
			vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
			base = vec3(0.02);
			glow = sky_of(reflect(look, nw)) * 0.5;
		} else if (part == 2.0) base = vec3(0.022);
		else if (part == 3.0) { base = vec3(0.45); glow = vec3(1.0, 0.92, 0.78) * (0.12 + 3.4 * night); }
		else if (part == 4.0) { base = vec3(0.22, 0.012, 0.010); glow = vec3(1.0, 0.04, 0.02) * (0.04 + 1.4 * night); }
		else glow = sky_c * 0.10 * (0.4 + 0.6 * nw.y);
	}
	ALBEDO = seen((base * li + glow) * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
