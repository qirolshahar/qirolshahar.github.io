shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The crowns of Samarkand's trees near by: bent cards with photographed twigs. How much sun reaches every card
// is known for sixteen turns of the tree; the light that comes through the leaves glows when you look towards the sun.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_weave.gdshaderinc"
uniform sampler2DArray twigs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int kind = 0;
uniform float wind = 1.0;
// the twigs were photographed in dull light; this brings each kind back to what its leaves are in the sun: plane, elm, mulberry, pine, poplar, juniper
const vec3 FRESH[6] = vec3[6](vec3(1.24, 1.42, 1.02), vec3(1.38, 1.58, 1.12), vec3(1.42, 1.60, 1.10), vec3(2.15, 2.28, 2.10), vec3(1.30, 1.48, 1.10), vec3(1.62, 1.84, 1.62));
varying vec3 wp;
varying vec4 haze;
varying flat float pic;
varying float sun;
varying float sk;
varying vec3 tone;
varying float lit;
varying flat float gone;
void vertex() {
	gone = smoothstep(near_r * 0.86, near_r, distance(CAMERA_POSITION_WORLD.xz, MODEL_MATRIX[3].xz));
	sun = of_sixteen(floor(INSTANCE_CUSTOM.x + 0.5), CUSTOM0, CUSTOM1, CUSTOM2, CUSTOM3) * past_houses(INSTANCE_CUSTOM.z, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	sun *= sun_was.y / to_sun.y;                       // (a crown stands in the sun's way however low it is)
	float wide = step(1.5, INSTANCE_CUSTOM.w);         // out on Shirin's lawns the light comes in from all round
	sun = max(sun, wide * (0.10 + 0.22 * COLOR.r));
	sk = mix(0.11, 0.58, wide) + mix(0.89, 0.86, wide) * COLOR.r;                        // (some light always gets in from the sunny ground)
	pic = floor(COLOR.g * 4.0 + 0.5) + float(kind * 4);
	float r = COLOR.b;
	float q = fract(INSTANCE_CUSTOM.y * 7.13 + r * 0.35);
	tone = mix(vec3(0.84, 0.98, 0.90), vec3(1.04, 1.06, 0.84), q);
	tone *= FRESH[kind];
	if (INSTANCE_CUSTOM.y > 1.5) tone = mix(vec3(3.1, 0.92, 0.34), vec3(3.3, 0.46, 0.36), fract(INSTANCE_CUSTOM.y) * 0.7 + r * 0.3);     // autumn
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = TIME * 1.7 + at.x * 0.23 + at.z * 0.19 + r * 6.28;
	at += vec3(sin(w), 0.35 * sin(w * 1.7), cos(w * 0.8)) * (0.05 + 0.09 * COLOR.a) * wind;
	wp = at;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	lit = (INSTANCE_CUSTOM.w - 2.0 * wide) * clamp(1.15 - COLOR.a * 2.6, 0.0, 1.0);
	haze = air(wp, CAMERA_POSITION_WORLD);
	// a twig at a time goes over into the tree's picture, the crown only seems to thin a little
	if (gone >= 1.0 || fract(r * 61.7 + 0.31) < gone) VERTEX = vec3(0.0);
}
void fragment() {
	// leaves right before the eye would hide the car or the one who walks: they make way
	float away = 1.0 - smoothstep(2.2, 6.0, distance(wp, CAMERA_POSITION_WORLD));
	if (away > 0.0 && woven(FRAGCOORD.xy) < away) discard;
	vec4 t = texture(twigs, vec3(UV, pic), -0.6);
	// from further off the leaves run together in the picture and a twig would look like one big leaf:
	// its edge is broken up again, leaf by leaf, as long as a leaf is a pixel or more
	vec2 gx = dFdx(UV) * 1024.0;
	vec2 gy = dFdy(UV) * 1024.0;
	float lod = 0.5 * log2(max(max(dot(gx, gx), dot(gy, gy)), 1.0));
	vec2 cell = floor(UV * 44.0 + vec2(0.0, 0.5 * floor(mod(UV.x * 44.0, 2.0))));
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233)) + pic * 7.1) * 43758.5453);
	if (t.a < 0.44 + (h - 0.42) * 0.62 * smoothstep(0.8, 2.2, lod) * (1.0 - smoothstep(3.4, 4.8, lod))) discard;
	vec3 base = dec(t.rgb) * tone * (1.02 + 0.48 * h);
	base = mix(vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(0.90, 1.05, 0.78), base, 0.78);        // olive, not lemon
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	float through = max(dot(look, to_sun), 0.0);
	through *= through;
	vec3 col = base * (sun_c * sun * (0.66 + 0.40 * through) + (sky_c * (sk * 1.24 + 0.56) + sun_c * 0.085) + lamp_c * lit * 0.5);
	col += base * vec3(0.80, 1.00, 0.44) * sun_c * (sun * (0.10 + 0.42 * through));      // what shines through the leaves
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
