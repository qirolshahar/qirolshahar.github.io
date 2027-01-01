shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// A tree from afar: one of eight views of it, sunlight and skylight photographed apart.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_weave.gdshaderinc"
uniform sampler2D views : filter_linear_mipmap, repeat_disable;            // 8 across, one row a tree
uniform float rows = 1.0;
varying vec4 haze;
varying vec2 uv0;
varying vec2 uv1;
varying float mixv;
varying vec3 leaf;
varying vec3 light;                                                       // sun, sky, lamps for this tree
varying float hy;
varying float foot;                                                       // the sun that gets to the trunk under the crowns
varying flat float come;                                                  // 0 the real tree stands here, 1 its picture
varying float up;                                                         // metres above the ground
varying vec2 twig;                                                        // the picture in squares as big as a twig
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
	come = near_r > 0.0 ? smoothstep(near_r * 0.86, near_r, distance(CAMERA_POSITION_WORLD.xz, o.xz)) : 1.0;
	if (come <= 0.0) p = o - vec3(0.0, 200.0, 0.0);
	float b = (atan(-to.z, to.x) - INSTANCE_CUSTOM.y + turn_by) / 6.2831853 * 8.0;
	b = mod(b + 16.0, 8.0);
	float v = floor(b);
	mixv = smoothstep(0.3, 0.7, b - v);
	float row = floor(INSTANCE_CUSTOM.x);
	foot = clamp((INSTANCE_CUSTOM.x - row - 0.1) / 0.8, 0.0, 1.0);
	foot = turned > 0.0 ? mix(foot, sun_in_air(o + vec3(to_sun.x * 2.5, 2.0, to_sun.z * 2.5), vec3(0.0), CAMERA_POSITION_WORLD), turned) : foot;
	up = (1.0 - UV.y) * big * s;
	twig = UV * big * s / 0.45;
	uv0 = vec2((v + UV.x) / 8.0, (row + UV.y) / rows);
	uv1 = vec2((mod(v + 1.0, 8.0) + UV.x) / 8.0, uv0.y);
	leaf = COLOR.rgb;
	light = vec3(past_houses(INSTANCE_CUSTOM.z, vec3(o.x, p.y, o.z), CAMERA_POSITION_WORLD) * sun_was.y / to_sun.y, 1.0, INSTANCE_CUSTOM.w);
	hy = UV.y;
	haze = air(p, CAMERA_POSITION_WORLD);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	vec4 t = mix(texture(views, uv0), texture(views, uv1), mixv);
	if (come < 1.0) {
		// twig by twig, the trunk at once
		vec2 q = floor(twig + 0.3 * sin(twig.yx * 2.3));
		float h = fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
		if (t.b > 0.5 ? h >= come : come < 0.5) discard;
	}
	if (t.a < 0.38) discard;
	vec3 green = mix(vec3(dot(leaf, vec3(0.30, 0.59, 0.11))) * vec3(0.90, 1.05, 0.78), leaf, 0.78) * 0.92;
	vec3 base = mix(mix(vec3(0.58, 0.57, 0.53), vec3(0.24, 0.215, 0.17), smoothstep(1.2, 1.7, up)), green, t.b);
	// under the crowns the trunks stand in the shade of the whole row
	float low = 1.0 - smoothstep(5.0, 10.0, up);
	t.r *= mix(1.0, foot, low);
	t.g *= mix(1.0, 0.35 + 0.65 * foot, low);
	vec3 col = base * (sun_c * (t.r * light.x * mix(1.6, 2.15, t.b)) + sky_c * (t.g * 1.20 + 0.44) + sun_c * 0.079 + lamp_c * (light.z * 0.4 * smoothstep(0.3, 1.0, hy)));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
