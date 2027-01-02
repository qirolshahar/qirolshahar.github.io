shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// A tree from afar: its picture from one of eight or sixteen sides, taken of the same twigs and the same bark the real one has
// (tools/samarkand/far_trees.gd), lit here by the same sums as in sam_leaf and sam_wood. What is changed there is changed here too.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_weave.gdshaderinc"
uniform sampler2D views : filter_linear_mipmap, repeat_disable;           // 16 x 9 pictures: what light falls on, shape
uniform sampler2D view_light : filter_linear_mipmap, repeat_disable;      // sun (middle, cos, sin of the tree's turn), sky
uniform vec4 first_at[16];                                                      // where a shape's first picture lies, how many sides, how high
uniform vec3 wood[16];                                                    // the bark's colour for each shape
uniform vec2 frame_box[256];                                                    // from .. to in metres across, sixteen for each shape
// as in sam_leaf: plane, elm, mulberry, pine, poplar, juniper
const vec3 FRESH[6] = vec3[6](vec3(1.24, 1.42, 1.02), vec3(1.38, 1.58, 1.12), vec3(1.42, 1.60, 1.10), vec3(2.15, 2.28, 2.10), vec3(1.30, 1.48, 1.10), vec3(1.62, 1.84, 1.62));
const int KIND[16] = int[16](0, 0, 0, 0, 0, 0, 1, 1, 2, 2, 4, 5, 3, 3, 2, 1);
// (v167: eight of them. A phone may allow fifteen with the engine's own, and with sixteen there was no tree at all)
varying vec4 haze;
varying vec4 v_across;                                                    // across: in the one picture, in the next, from the top; crown: the sun the houses leave it
varying vec4 v_look;                                                      // look; up: metres of the tree's own above the ground
varying vec4 v_twig;                                                      // twig: the picture in squares as big as a twig; wide; lamps
varying flat vec4 v_cell;                                                 // cell: column of the one, of the next, row; mixv
varying flat vec4 v_tone;                                                 // tone; come: 0 the real tree stands here alone, 1 its picture is all there
varying flat vec4 v_turn;                                                 // turned_to: cos, sin of the turn against the sun; trunk: the sun there is for it, and under the neighbours' crowns
varying flat vec4 v_trunk;                                                // trunk_c; lime
void vertex() {
	vec3 across; vec3 cell; vec3 tone; vec3 look; vec3 trunk_c; vec2 turned_to; vec2 trunk; vec2 twig;
	float mixv; float crown; float wide; float lamps; float come; float up; float lime;
	// INSTANCE_CUSTOM: shape + sun under the crowns, turn of the tree in radians, how much of the sun it gets, lamps (+2: out on Shirin's lawns)
	// COLOR: the number that gives it its hue, -, how high it is limed
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 to = CAMERA_POSITION_WORLD - o;
	to.y = 0.0;
	to = normalize(to + vec3(1e-4, 0.0, 0.0));
	vec3 side = vec3(to.z, 0.0, -to.x);
	int v = int(INSTANCE_CUSTOM.x);
	vec4 a = first_at[v];
	float b = mod((atan(-to.z, to.x) - INSTANCE_CUSTOM.y) / 6.2831853 * a.z + a.z * 4.0, a.z);
	float k0 = min(floor(b), a.z - 1.0);
	float k1 = mod(k0 + 1.0, a.z);
	mixv = smoothstep(0.38, 0.62, b - k0);
	vec2 b0 = frame_box[v * 16 + int(k0)];
	vec2 b1 = frame_box[v * 16 + int(k1)];
	float x = mix(min(b0.x, b1.x), max(b0.y, b1.y), VERTEX.x + 0.5);
	up = mix(-0.1, a.w, VERTEX.y);
	across = vec3((x - b0.x) / (b0.y - b0.x), (x - b1.x) / (b1.y - b1.x), 1.0 - VERTEX.y);
	cell = vec3(a.x + k0, a.x + k1, a.y);
	vec3 p = o + side * (x * s) + vec3(0.0, up * sy, 0.0);
	// the picture comes, twig by twig, before the real twigs go: the crown never thins
	come = near_r > 0.0 ? smoothstep(near_r * 0.70, near_r * 0.84, distance(CAMERA_POSITION_WORLD.xz, o.xz)) : 1.0;
	if (come <= 0.0) p = o - vec3(0.0, 200.0, 0.0);
	twig = vec2(x * s, up * sy) / 0.45;
	wide = step(1.5, INSTANCE_CUSTOM.w);
	float hue = COLOR.r;
	// (every twig near by has a hue of its own out of a third of the range; here it is their mean)
	float h0 = fract(hue * 7.13);
	float past = max(h0 + 0.35 - 1.0, 0.0);
	tone = mix(vec3(0.84, 0.98, 0.90), vec3(1.04, 1.06, 0.84), ((1.0 - h0 > 0.35 ? 0.35 * (h0 + 0.175) : (1.0 - h0) * (1.0 + h0) * 0.5) + past * past * 0.5) / 0.35);
	if (hue > 1.5) tone = mix(vec3(3.1, 0.92, 0.34), vec3(3.3, 0.46, 0.36), fract(hue) * 0.7 + 0.15);
	tone *= hue > 1.5 ? vec3(1.0) : FRESH[KIND[v]];
	float turn = INSTANCE_CUSTOM.y + turn_by;
	turned_to = vec2(cos(turn), sin(turn));
	crown = past_houses(INSTANCE_CUSTOM.z, p, CAMERA_POSITION_WORLD) * sun_was.y / to_sun.y;
	float foot = clamp((INSTANCE_CUSTOM.x - float(v) - 0.1) / 0.8, 0.0, 1.0);
	foot = turned > 0.0 ? mix(foot, sun_in_air(o + vec3(to_sun.x * 2.5, 2.0, to_sun.z * 2.5), vec3(0.0), CAMERA_POSITION_WORLD), turned) : foot;
	trunk = vec2((wide > 0.5 ? min(INSTANCE_CUSTOM.z, 1.0) * 0.85 : INSTANCE_CUSTOM.z) / to_sun.y, foot);
	lamps = INSTANCE_CUSTOM.w - 2.0 * wide;
	lime = COLOR.b;
	trunk_c = wood[v];
	look = p - CAMERA_POSITION_WORLD;
	haze = air(p, CAMERA_POSITION_WORLD);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	v_across = vec4(across, crown);
	v_look = vec4(look, up);
	v_twig = vec4(twig, wide, lamps);
	v_cell = vec4(cell, mixv);
	v_tone = vec4(tone, come);
	v_turn = vec4(turned_to, trunk);
	v_trunk = vec4(trunk_c, lime);
}
void fragment() {
	vec3 across = v_across.xyz; float crown = v_across.w;
	vec3 look = v_look.xyz; float up = v_look.w;
	vec2 twig = v_twig.xy; float wide = v_twig.z; float lamps = v_twig.w;
	vec3 cell = v_cell.xyz; float mixv = v_cell.w;
	vec3 tone = v_tone.xyz; float come = v_tone.w;
	vec2 turned_to = v_turn.xy; vec2 trunk = v_turn.zw;
	vec3 trunk_c = v_trunk.xyz; float lime = v_trunk.w;
	vec2 q = floor(twig + 0.3 * sin(twig.yx * 2.3));
	float h = fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
	// from one side to the next twig by twig as well, the trunk at once: two half pictures on top of each other would be a blur
	bool next = mixv > (up < 4.5 ? 0.5 : 0.04 + 0.92 * h);
	float u = next ? across.y : across.x;
	if (u < 0.0 || u > 1.0) discard;
	vec2 uv = vec2(((next ? cell.y : cell.x) + clamp(u, 0.004, 0.996)) / 16.0, (cell.z + clamp(across.z, 0.004, 0.996)) / 9.0);
	vec2 dx = vec2(dFdx(across.x) / 16.0, dFdx(across.z) / 9.0);
	vec2 dy = vec2(dFdy(across.x) / 16.0, dFdy(across.z) / 9.0);
	vec4 t = textureGrad(views, uv, dx, dy);
	if (t.a < 0.42) discard;
	vec4 l = textureGrad(view_light, uv, dx, dy);
	vec3 c = dec(t.rgb);
	// the picture is a sum of leaves and wood, and wood is kept in red alone: what red there is more than leaves have is wood
	float stem = max(c.r - c.g * 0.96, 0.0);
	c.r -= stem;
	float leaf = 1.0 - clamp(stem * 4.0, 0.0, 1.0);
	if (come < 1.0 && (leaf > 0.5 ? h >= come : come < 0.5)) discard;
	float sun = clamp(l.r + (l.g * 2.0 - 1.0) * turned_to.x + (l.b * 2.0 - 1.0) * turned_to.y, 0.0, 1.0);
	float lit = lamps * clamp(1.15 - up / 32.0 * 2.6, 0.0, 1.0);
	// the leaves
	vec3 base = c * 0.5 * tone;
	base = mix(vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(0.90, 1.05, 0.78), base, 0.78);
	float through = max(dot(normalize(look), to_sun), 0.0);
	through *= through;
	float s = max(sun * crown, wide * (0.10 + 0.22 * l.a));
	float sk = mix(0.11, 0.58, wide) + mix(0.89, 0.86, wide) * l.a;
	vec3 green = base * (sun_c * s * (0.66 + 0.40 * through) + (sky_c * (sk * 1.24 + 0.56) + sun_c * 0.085) + lamp_c * lit * 0.5);
	green += base * vec3(0.80, 1.00, 0.44) * sun_c * (s * (0.10 + 0.42 * through));
	// the wood: under the crowns it stands in the shade of the whole row
	float low = (1.0 - smoothstep(5.0, 11.0, up)) * (1.0 - wide);
	vec3 bark = stem * trunk_c;
	bark = mix(bark, vec3(0.62, 0.61, 0.57) * (0.75 + 0.5 * bark.g) * (1.0 - leaf), 1.0 - smoothstep(lime, lime + 0.04, up));
	s = max(sun * trunk.x, wide * 0.22) * mix(1.0, trunk.y, low);
	sk = mix(0.16 + 0.84 * l.a, 0.55 + 0.55 * l.a, wide) * mix(1.0, 0.35 + 0.65 * trunk.y, low);
	vec3 brown = bark * (sun_c * (s + 0.05) + sky_c * sk + lamp_c * lit);
	vec3 col = brown + green;
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
