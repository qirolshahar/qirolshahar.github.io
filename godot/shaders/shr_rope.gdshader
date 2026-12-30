shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
// Steel ropes and stay cables: a line of points turned to face the eye and shaded as a round bar. Never thinner than a point of the
// screen: further off it lets through what is behind it instead of breaking into dots.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/shr_bridge.gdshaderinc"
varying vec3 wp;
varying vec4 haze;
varying vec3 across;
varying float cover;
varying flat float mat;
void vertex() {
	float r = COLOR.a / 4.0;
	vec3 c = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - c;
	float d = length(to);
	across = normalize(cross(NORMAL, to)) * UV.y;
	float px = d * 1.1 / (PROJECTION_MATRIX[1][1] * -VIEWPORT_SIZE.y);
	px = abs(px);
	float w = max(r + px * 0.35, px);
	cover = min(r / w * 1.15, 1.0);
	wp = c + across * w;
	mat = floor(COLOR.r * 255.0 / 16.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
	float s = clamp(UV.y, -1.0, 1.0);
	vec3 n = normalize(normalize(across * sign(UV.y + 1e-5)) * s + look * sqrt(max(1.0 - s * s, 0.0)));
	bool steel = mat < 12.5;
	// the lay of the strands, a dark thread winding round
	float twist = steel ? 0.80 + 0.20 * sin(UV.x * 210.0 + s * 3.0) : 1.0 - 0.10 * smoothstep(0.86, 1.0, sin(UV.x * 5.2 + s * 1.4));
	vec3 base = (steel ? vec3(0.42, 0.43, 0.44) : vec3(0.68, 0.68, 0.66)) * twist;
	vec3 col = base * (sun_c * max(dot(n, to_sun), 0.0) / to_sun.y + sky_c * (0.72 + 0.28 * n.y));
	if (steel) col = mix(col, sky_of(reflect(-look, n)) * 0.7, 0.30);
	if (night > 0.0) {
		vec2 br = on_bridge(wp);
		float k = max(wp.y + 54.5, 0.0);
		col += base * night * (steel ? lamp_c * 0.35 : vec3(1.0, 0.80, 0.55) * (0.30 * exp(-k / 24.0) + 0.05));
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
	ALPHA = cover * smoothstep(1.0, 0.72, abs(UV.y));
}
