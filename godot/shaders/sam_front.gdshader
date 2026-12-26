shader_type spatial;
render_mode unshaded, shadows_disabled;
// The fronts on the streets with their real depth: windows set back, pilasters and arches standing out.
// One shape is drawn many times; where its light lies in the picture of all walls stands in a small table.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2DArray front : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray frontn : filter_linear_mipmap, repeat_enable;       // rg: normal, b: height
uniform sampler2DArray mask : filter_linear_mipmap, repeat_disable;        // the shadows its own edges throw, 16 bearings of the sun
uniform sampler2D wall_light : filter_linear_mipmap, repeat_disable;
uniform sampler2D wall_lamp : filter_linear_mipmap, repeat_disable;
uniform sampler2D ids : filter_nearest, repeat_disable;
uniform int tile = 0;
uniform float shop = 2.0;                              // up to this height of the picture (0 the top) the panes are not a shop's; 2: none are, -1: all, without a sign of its own
varying vec3 wp;
varying vec4 haze;
varying vec2 lu;
varying vec3 tw;
varying vec3 nf;
varying vec3 nv;
varying flat float dir;
varying flat float rnd;
void vertex() {
	vec4 q = texelFetch(ids, ivec2(INSTANCE_CUSTOM.xy + 0.5), 0);
	lu = vec2(q.x + VERTEX.x * q.y, q.z + VERTEX.y * q.w);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tw = normalize(mat3(MODEL_MATRIX) * vec3(1.0, 0.0, 0.0));
	nf = normalize(mat3(MODEL_MATRIX) * vec3(0.0, 0.0, 1.0));
	nv = normalize(mat3(MODEL_MATRIX) * NORMAL);
	dir = INSTANCE_CUSTOM.z;
	rnd = INSTANCE_CUSTOM.w;
	haze = air(wp, CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 uv = vec3(UV.x, 1.0 - UV.y, float(tile));
	vec4 t = texture(front, uv);
	vec3 li = vec3(texture(wall_light, lu).rg, 0.0);
	if (lamp_c.r > 0.001) li.b = texture(wall_lamp, lu).r;
	li.gb *= li.gb * 2.0;
	li.g = 0.20 + 0.80 * li.g;                       // and what the sunlit street throws into the shade
	vec3 base = dec(t.rgb) * mix(COLOR.rgb, vec3(1.0), smoothstep(0.02, 0.30, t.a));
	float ao = 1.0 - 0.36 * COLOR.a;                // the sides of windows and pilasters see less of the sky
	vec3 n = nv;
	if (dot(nv, nf) > 0.9) {
		vec2 m = texture(frontn, uv).rg * 2.0 - 1.0;
		n = normalize(nf + tw * m.x + vec3(0.0, m.y, 0.0));
	}
	float sun = 0.0;
	if (dir > -0.5) {
		int k = int(dir + 0.5);
		vec4 mk = texture(mask, vec3(uv.xy, float(tile * 4 + k / 4)));
		int c = k - (k / 4) * 4;
		sun = li.r * (c == 0 ? mk.r : c == 1 ? mk.g : c == 2 ? mk.b : mk.a);
	}
	float nl = max(dot(n, to_sun), 0.0) / to_sun.y;
	vec3 col = base * (sun_c * (sun * nl) + sky_c * (li.g * ao * (0.8 + 0.2 * n.y)) + lamp_c * li.b * ao);
	// the signs over the shops shine after dark
	if (night > 0.0 && shop == 0.0 && t.a < 0.02) col += base * night * 0.9 * smoothstep(0.110, 0.125, uv.y) * (1.0 - smoothstep(0.262, 0.277, uv.y)) * step(0.9, dot(nv, nf));
	if (t.a > 0.02) {
		vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
		vec3 rd = reflect(-look, normalize(nf + tw * (rnd - 0.5) * 0.03));
		float fr = 0.09 + 0.60 * pow(1.0 - max(dot(look, nf), 0.0), 4.0);
		vec3 far_ = mix(sky_c * vec3(0.10, 0.10, 0.085), sky_of(rd), smoothstep(0.02, 0.30, rd.y)) * (0.35 + 0.65 * min(li.g * 1.6, 1.0));
		vec3 gl = base * 0.45 * sky_c * li.g * ao + far_ * fr;
		float inside = step(shop, uv.y);
		// in a shop the lamps are on by day too: what it sells is seen through the pane
		gl += base * vec3(0.34, 0.31, 0.25) * inside * (0.75 + 0.5 * night);
		if (night > 0.0 && inside < 0.5) {
			float r = fract(sin((rnd * 91.7 + float(tile)) * 12.9898) * 43758.5453);
			gl += step(0.60, r) * night * mix(vec3(0.86, 0.53, 0.24), vec3(0.30, 0.33, 0.35), step(0.93, r)) * (0.78 + 0.22 * sin((wp.x + wp.z) * 21.0)) * (0.30 + 0.5 * fract(r * 17.0)) * (0.6 + 0.4 * uv.y);
		}
		col = mix(col, gl, t.a);
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
