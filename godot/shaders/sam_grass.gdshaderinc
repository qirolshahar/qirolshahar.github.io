// What sam_grass.gdshader (the city) and shr_grass.gdshader (Shirin) have in common.
#ifdef SHIRIN
#include "res://shaders/shr_light.gdshaderinc"
uniform sampler2D amb : filter_linear, repeat_disable;
uniform vec4 amb_area;
uniform vec3 to_u;
uniform vec3 to_v;
#define THROWN vec3(0.0)
#else
#define THROWN thrown()
#include "res://shaders/sam_air.gdshaderinc"
#endif
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap, repeat_enable;
#ifndef SHIRIN
uniform sampler2D sun_map : filter_linear, repeat_disable;
uniform sampler2D amb_map : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
uniform float size[26];
#endif
uniform float full = 6.0;                              // every blade stands up to here, fewer and wider ones beyond
uniform float reach = 60.0;
varying vec3 col;
varying vec4 haze;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(UV.x - 0.5, 0.0, UV.y - 0.5, 1.0)).xyz;
	float d = distance(root, CAMERA_POSITION_WORLD);
	int bit = int(UV.y * 3.999) * 4 + int(UV.x * 3.999);
	int mask = bit < 8 ? int(INSTANCE_CUSTOM.r + 0.5) : int(INSTANCE_CUSTOM.g + 0.5);
	bool on = ((mask >> (bit & 7)) & 1) == 1;
	bool yard = INSTANCE_CUSTOM.b > 0.5;
	float h1 = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float h2 = fract(h1 * 57.31 + COLOR.a * 3.7);
	float keep = min(1.0, pow(full / max(d, 0.1), 1.5));
	float v = textureLod(noise, root.xz * 0.0083, 0.0).r;
	float v2 = textureLod(noise, root.zx * 0.093, 0.0).r;
#ifdef SHIRIN
	// (as shr_ground.gdshader colours the lawn below: lush, dry and bare by turns)
	vec2 uv = vec2(dot(to_u.xy, root.xz - here.xz) + to_u.z, dot(to_v.xy, root.xz - here.xz) + to_v.z);
	float big = textureLod(noise, uv * 0.0061, 0.0).r - 0.5;
	float mid = textureLod(noise, uv * 0.043, 0.0).g - 0.5;
	vec3 g = dec(textureLod(tex, vec3(uv / 3.1, 7.0), 3.0).rgb);
	float l = dot(g, vec3(0.3, 0.6, 0.1));
	vec3 base = mix(vec3(l), g, 0.78) * vec3(0.63, 0.82, 0.52) * (1.0 + 0.95 * big + 0.55 * mid) * 1.12;
	base = mix(base, l * vec3(0.86, 0.80, 0.42), smoothstep(0.50, 0.78, textureLod(noise, uv * 0.019 + 0.37, 0.0).r) * 0.55);
	on = on && h1 > 0.75 * smoothstep(0.70, 0.80, textureLod(noise, uv * 0.031 + 0.13, 0.0).b);
#else
	vec3 base = dec(textureLod(tex, vec3(root.xz / size[7], 7.0), 3.0).rgb);
	base = mix(base, vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(0.90, 1.08, 0.58), 0.38) * vec3(0.66, 0.78, 0.68);
#endif
	float tall = mix(0.040, 0.092, h2) * (0.75 + 0.6 * v2);
	float dry = step(0.965, h1);
	if (yard) {
		// weeds: only where the ground itself shows them, in tufts, some long and gone to straw
		float w = smoothstep(0.44, 0.62, v * 0.55 + v2 * 0.30 + textureLod(noise, root.xz * 0.031 + 0.21, 0.0).r * 0.30 - 0.02);
		float tuft = textureLod(noise, root.xz * 0.61, 0.0).g;
		on = on && h1 < w * 0.75 * smoothstep(0.36, 0.60, tuft);
		tall = mix(0.05, 0.24, h2 * h2) * (0.6 + 0.9 * tuft);
		dry = step(0.62, h1 / max(w * 0.75, 0.01) * 0.5 + h2 * 0.5);
		base = mix(base, vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(0.98, 1.04, 0.60), 0.55) * 0.95;
	}
#ifndef SHIRIN
	base *= (0.80 + 0.40 * v) * (0.88 + 0.24 * v2);
#endif
	base = mix(base, vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(1.75, 1.42, 0.78), dry * 0.75) * (0.84 + 0.32 * h2);
	float grow = on && COLOR.g < keep ? 1.0 : 0.0;
	grow *= smoothstep(keep, keep * 0.82, COLOR.g) * 0.5 + 0.5;
	grow *= 1.0 - smoothstep(reach * 0.72, reach, d);
	float up = COLOR.r;
	float a = COLOR.b * 6.2831853 + h1 * 6.0;
	vec2 to = vec2(cos(a), sin(a));
	float thick = 0.0041 * (yard ? 1.25 : 1.0) * min(pow(keep, -0.62), 7.0) * (0.8 + 0.5 * h2);
	float side = UV2.x;                      // -1, 1 at its foot, 0 at its tip
	float gust = sin(TIME * 1.7 + root.x * 0.31 + root.z * 0.23) * 0.5 + sin(TIME * 3.9 + root.x * 1.1 - root.z * 0.9) * 0.25;
	float lean = tall * (0.30 + 0.55 * h2) * up * up;
	vec3 p = root + vec3(-to.y, 0.0, to.x) * side * thick * (1.0 - up * 0.75) * step(0.001, grow);
	p += vec3(to.x, 0.0, to.y) * lean * grow + vec3(0.8, 0.0, 0.6) * gust * tall * 0.22 * up * up * grow;
	p.y += tall * up * grow - 0.012 * (1.0 - up);
	if (grow <= 0.0) p = root - vec3(0.0, 0.5, 0.0);

#ifdef SHIRIN
	float sun = sun_seen(root + vec3(0.0, 0.05, 0.0), vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD);
	vec2 am = textureLod(amb, (uv - amb_area.xy) / amb_area.zw, 0.0).rg;
	am = vec2(am.r * 0.62 + 0.38, am.g * 1.6);
#else
	vec2 m = (root.xz - area.xy) / area.zw;
	float sun = day_ground(textureLod(sun_map, m, 0.0).r, root, CAMERA_POSITION_WORLD);
	vec2 am = textureLod(amb_map, m, 0.0).rg;
	am *= am * 2.0;
	am.r = corner(am.r);
#endif
	sun *= mix(1.0, sun_was.y / to_sun.y, 0.5);        // (blades stand up to a low sun)
	vec3 cs = car_shade(root);
	vec3 look = normalize(CAMERA_POSITION_WORLD - root);
	float through = pow(max(dot(-look, to_sun), 0.0), 3.0);          // the sun behind a blade shines through it
	float edge_on = 0.72 + 0.46 * abs(dot(vec2(-to.y, to.x), normalize(to_sun.xz)));
	float deep = mix(0.42, 1.22, up);
	if (wet > 0.0) base *= 1.0 - 0.30 * wet;
	col = base * (sun_c * (sun * cs.x * (edge_on * mix(0.50, 1.18, up) + through * 1.3 * up)) + (sky_c * am.r + THROWN + lamp_c * am.g) * cs.y * deep + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps * deep));
	haze = air(p, CAMERA_POSITION_WORLD);
	VERTEX = p;
}

void fragment() {
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
