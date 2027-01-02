shader_type spatial;
render_mode unshaded, shadows_disabled;
// The fronts on the streets with their real depth: windows set back, pilasters and arches standing out.
// One shape is drawn many times; where its light lies in the picture of all walls stands in a small table.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_house.gdshaderinc"
uniform sampler2DArray front : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray frontn : filter_linear_mipmap, repeat_enable;       // rg: normal, b: height
uniform sampler2DArray mask : filter_linear_mipmap, repeat_disable;        // the shadows its own edges throw, 16 bearings of the sun
uniform sampler2D wall_light : filter_linear_mipmap, repeat_disable;
uniform sampler2D wall_lamp : filter_linear_mipmap, repeat_disable;
uniform sampler2D ids : filter_nearest, repeat_disable;
uniform int tile = 0;
uniform vec2 metres = vec2(8.0, 3.6);                   // how large one picture is
uniform float foot = 0.0;                              // 1: it stands on the ground
uniform vec2 room = vec2(0.0, 3.0);                    // which of the rooms may be behind its shop windows: the first, how many
uniform float shop = 2.0;                              // up to this height of the picture (0 the top) the panes are not a shop's; 2: none are, -1: all, without a sign of its own
// (v167: eight of them, a phone may allow fifteen with the engine's own)
varying vec4 haze;
varying vec4 v_wp;                                      // wp; wall_at: metres from the left foot of this piece
varying vec4 v_nv;                                      // nv; wall_at.y
varying vec4 v_tw;                                      // tw; lu: its place in the picture of the light
varying vec4 v_nf;                                      // nf; lu.y
varying flat vec4 v_paint;                              // paint; code, 0: a photograph shows this house; else the kind of its window frames
varying flat vec4 v_grown;                              // grown; dir; rnd
varying flat float house;
void vertex() {
	vec3 wp; vec3 tw; vec3 nf; vec3 nv; vec3 paint; vec2 lu; vec2 wall_at; vec2 grown; float dir; float rnd; float code;
	vec4 q = texelFetch(ids, ivec2(INSTANCE_CUSTOM.xy + 0.5), 0);
	lu = vec2(q.x + VERTEX.x * q.y, q.z + VERTEX.y * q.w);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tw = normalize(mat3(MODEL_MATRIX) * vec3(1.0, 0.0, 0.0));
	nf = normalize(mat3(MODEL_MATRIX) * vec3(0.0, 0.0, 1.0));
	nv = normalize(mat3(MODEL_MATRIX) * NORMAL);
	grown = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	wall_at = vec2(dot(wp - MODEL_MATRIX[3].xyz, tw), wp.y - MODEL_MATRIX[3].y);
	dir = INSTANCE_CUSTOM.z;
	rnd = fract(INSTANCE_CUSTOM.w);
	code = INSTANCE_CUSTOM.w;
	house = house_no(COLOR.rgb);
	paint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));      // (the paint is given as the eye sees it, the light is reckoned as it is)
	haze = air(wp, CAMERA_POSITION_WORLD);
	v_wp = vec4(wp, wall_at.x);
	v_nv = vec4(nv, wall_at.y);
	v_tw = vec4(tw, lu.x);
	v_nf = vec4(nf, lu.y);
	v_paint = vec4(paint, code);
	v_grown = vec4(grown, dir, rnd);
}
vec4 pick4(int k) { k &= 3; return vec4(float(k == 0), float(k == 1), float(k == 2), float(k == 3)); }
void fragment() {
	vec3 wp = v_wp.xyz; vec2 wall_at = vec2(v_wp.w, v_nv.w); vec3 nv = v_nv.xyz;
	vec3 tw = v_tw.xyz; vec3 nf = v_nf.xyz; vec2 lu = vec2(v_tw.w, v_nf.w);
	vec3 paint = v_paint.xyz; float code = v_paint.w;
	vec2 grown = v_grown.xy; float dir = v_grown.z; float rnd = v_grown.w;
	vec3 uv = vec3(UV.x, 1.0 - UV.y, float(tile));
	vec4 t = texture(front, uv);
	vec3 li = vec3(texture(wall_light, lu).rg, 0.0);
	if (lamp_c.r > 0.001) li.b = texture(wall_lamp, lu).r;
	li.gb *= li.gb * 2.0;
	li.g = corner(li.g);
	vec3 base = dressed(dec(t.rgb), paint, texture(trim, uv).rgb, t.a, tile, int(code), house);
	base = mix(weather(base, dot(wp.xz, tw.xz), wall_at.y, rnd, foot, step(0.9, dot(nv, nf))), base, smoothstep(0.02, 0.30, t.a));
	float ao = 1.0 - 0.36 * COLOR.a;                // the sides of windows and pilasters see less of the sky
	vec3 n = nv;
	if (dot(nv, nf) > 0.9) {
		vec2 m = texture(frontn, uv).rg * 2.0 - 1.0;
		n = normalize(nf + tw * m.x + vec3(0.0, m.y, 0.0));
	}
	float sun = 0.0;
	li.r = day_air(li.r, wp, nf, CAMERA_POSITION_WORLD);
	if (turned > 0.5) {
		// the front's own shade is known for sixteen bearings of the sun: the two on either side of where it stands
		float at = (atan(dot(to_sun, tw), dot(to_sun, nf)) * 57.29578 + 90.0) / 11.25 - 0.5;
		if (at > -0.7 && at < 15.7) {
			at = clamp(at, 0.0, 15.0);
			int k = int(at);
			int k1 = min(k + 1, 15);
			vec4 a = texture(mask, vec3(uv.xy, float(tile * 4 + k / 4)));
			vec4 b = k1 / 4 == k / 4 ? a : texture(mask, vec3(uv.xy, float(tile * 4 + k1 / 4)));
			sun = li.r * mix(dot(a, pick4(k)), dot(b, pick4(k1)), at - float(k));
		}
	} else if (dir > -0.5) {
		int k = int(dir + 0.5);
		vec4 mk = texture(mask, vec3(uv.xy, float(tile * 4 + k / 4)));
		int c = k - (k / 4) * 4;
		sun = li.r * (c == 0 ? mk.r : c == 1 ? mk.g : c == 2 ? mk.b : mk.a);
	}
	float nl = max(dot(n, to_sun), 0.0) / to_sun.y;
	vec3 col = base * (sun_c * (sun * nl) + sky_c * BOUNCE * (li.g * ao * (0.8 + 0.2 * n.y)) + thrown() * ao + lamp_c * li.b * ao);
	// the signs over the shops shine after dark
	if (night > 0.0 && shop == 0.0 && t.a < 0.02) col += base * night * 0.16 * smoothstep(0.110, 0.125, uv.y) * (1.0 - smoothstep(0.262, 0.277, uv.y)) * step(0.9, dot(nv, nf));
	if (t.a > 0.02) {
		vec3 look = normalize(CAMERA_POSITION_WORLD - wp);
		vec3 into = vec3(dot(-look, tw), -look.y, max(dot(look, nf), 0.0));
		vec4 w = textureLod(panes, uv, 0.0);
		bool one = w.y > w.x;                          // a window of its own (or a pane of a glass wall)
		vec2 lo = one ? w.xz : vec2(0.0);
		vec2 hi = one ? w.yw : vec2(1.0);
		vec2 q = (vec2(UV.x, UV.y) - lo) / max(hi - lo, vec2(0.01));
		vec2 m = (hi - lo) * metres * grown;
		float seed = dice(floor(vec2(lo.x * 91.0 + float(tile), lo.y * 53.0 + rnd * 77.0) + 0.5));
		float fr = 0.085 + 0.62 * pow(1.0 - into.z, 4.0);
		vec3 across = mirrored_street(look, nf, tw, wall_at, seed, li.g);
		vec3 day = sky_c * li.g * ao;
		vec3 gl;
		if (uv.y >= shop) {
			// in a shop the lamps are on by day too: what it sells is seen through the pane
			gl = shop_behind(vec2(wall_at.x - (lo.x + hi.x) * 0.5 * metres.x * grown.x, wall_at.y - 1.65), into, room.x + floor(fract(rnd * 7.7 + lo.x * 3.1) * room.y));
			gl *= vec3(0.40, 0.385, 0.35) * (1.0 + 1.1 * night);
		} else {
			gl = room_behind(q, m, into, seed, day * 1.15) + base * 0.10 * day;
			if (night > 0.0) {
				float r = fract(seed * 43.7);
				vec3 lamp = mix(vec3(0.86, 0.53, 0.24), vec3(0.34, 0.37, 0.39), step(0.93, r)) * (0.30 + 0.5 * fract(r * 17.0));
				vec3 cloth = room_behind(q, m, into, seed, vec3(1.0));
				gl += step(0.60, r) * night * lamp * (0.25 + cloth * 2.6);
			}
		}
		col = mix(col, gl * (1.0 - fr) + across * fr * 1.6, uv.y >= shop ? smoothstep(0.15, 0.32, t.a) : t.a);
		float glint = pow(max(dot(reflect(-look, nf), to_sun), 0.0), 900.0);
		col += sun_c * glint * li.r * 6.0 * t.a;
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
