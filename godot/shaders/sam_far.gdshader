shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// A tree from afar: one of eight views of it, sunlight and skylight photographed apart.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2D views : filter_linear_mipmap, repeat_disable;            // 8 across, one row a tree
uniform float rows = 1.0;
uniform float cell = 60.0;
uniform vec3 near_at = vec3(1e9, 1e9, 0.0);             // from where the real trees are shown, and how far
varying vec4 haze;
varying vec2 uv0;
varying vec2 uv1;
varying float mixv;
varying vec3 leaf;
varying vec3 light;                                                       // sun, sky, lamps for this tree
varying float hy;
void vertex() {
	// INSTANCE_CUSTOM: row, turn of the tree in radians, how much of the sun it gets, lamps
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 to = CAMERA_POSITION_WORLD - o;
	to.y = 0.0;
	to = normalize(to + vec3(1e-4, 0.0, 0.0));
	vec3 side = vec3(to.z, 0.0, -to.x);
	float big = COLOR.a * 32.0;
	vec3 p = o + side * (VERTEX.x * s * big) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz) * big, 0.0);
	vec2 mid = (floor((o.xz - vec2(-1200.0, -980.0)) / cell) + 0.5) * cell + vec2(-1200.0, -980.0);
	if (distance(mid, near_at.xy) < near_at.z) p = o - vec3(0.0, 200.0, 0.0);
	float b = (atan(-to.z, to.x) - INSTANCE_CUSTOM.y) / 6.2831853 * 8.0;
	b = mod(b + 16.0, 8.0);
	float v = floor(b);
	mixv = smoothstep(0.3, 0.7, b - v);
	uv0 = vec2((v + UV.x) / 8.0, (INSTANCE_CUSTOM.x + UV.y) / rows);
	uv1 = vec2((mod(v + 1.0, 8.0) + UV.x) / 8.0, uv0.y);
	leaf = COLOR.rgb;
	light = vec3(INSTANCE_CUSTOM.z, 1.0, INSTANCE_CUSTOM.w);
	hy = UV.y;
	haze = air(p, CAMERA_POSITION_WORLD);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	vec4 t = mix(texture(views, uv0), texture(views, uv1), mixv);
	if (t.a < 0.38) discard;
	vec3 base = mix(vec3(0.30, 0.28, 0.23), leaf, t.b);
	vec3 col = base * (sun_c * (t.r * light.x * 1.6) + sky_c * (t.g * 1.2) + lamp_c * (light.z * 0.4 * smoothstep(0.3, 1.0, hy)));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
