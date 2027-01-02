shader_type spatial;
render_mode unshaded, shadows_disabled;
// Streets, pavements, lawns, kerbs and roofs of Samarkand: photographed surfaces under light worked out in Blender.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sun_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D edge_map : filter_linear, repeat_disable;        // beside the walls: grey, metres to the edge of the concrete along them (128: there, 64 to a metre); alpha, how trodden (and from 192 up in grey how much of it is lawn)
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
uniform float size[26];
uniform bool roof = false;
uniform bool mirrored = false;                         // the rain's own pass draws the standing water
varying vec3 wp;
varying vec4 haze;
varying float lay;
varying vec3 nw;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lay = COLOR.r * 255.0;
	nw = NORMAL;
	// The picture lies by the map's own metres; the upright side of a slab has it upright. (The rounded edges of the slabs
	// kept the coordinates of their old corner and were drawn out in stripes.)
	if (!roof && lay < 8.5) UV = abs(NORMAL.y) > 0.35 ? wp.xz : vec2(abs(NORMAL.x) > abs(NORMAL.z) ? wp.z : wp.x, wp.y);
	haze = air(wp, CAMERA_POSITION_WORLD);
}

void fragment() {
	int l = int(lay + 0.5);
	vec4 t = texture(tex, vec3(UV / size[l], float(l)));
	vec3 base = dec(t.rgb) * (roof ? COLOR.gba * COLOR.gba * 4.0 : vec3(1.0));
	float v = texture(noise, wp.xz * 0.0083).r;
	float v2 = texture(noise, wp.zx * 0.093).r;
	vec2 m = (wp.xz - area.xy) / area.zw;
	vec2 beside = roof || (l != 8 && l != 7) ? vec2(1.0, 0.0) : textureLod(edge_map, m, 0.0).ra;
	if ((l == 8 || l == 7) && !roof) {
		// lawn and bare earth grow into each other in tufts: how much of it is lawn is in the same picture (lawn.py), farther than a metre from a wall
		float lawn = l == 7 ? 1.0 : 0.0;
		float e = beside.r * 255.0;
		if (e > 191.5) {
			float n = texture(noise, wp.xz * 0.031 + 0.21).r;
			lawn = smoothstep(0.36, 0.64, (e - 192.0) / 63.0 + (v2 - 0.5) * 0.55 + (n - 0.5) * 0.45);
		}
		vec3 earth = base;
		if (lawn < 0.99) {
			if (l == 7) earth = dec(texture(tex, vec3(UV / size[8], 8.0)).rgb);
			// weeds and dry grass on the bare ground of yards and lots; where people walk and cars turn it is dust and gravel
			float trod = beside.g;
			vec3 grit = dec(texture(tex, vec3(UV / size[5] * 0.83, 5.0)).rgb);
			earth = mix(earth, mix(earth, grit, 0.55) * vec3(1.02, 0.99, 0.94), trod * smoothstep(0.30, 0.62, v2 * 0.6 + v * 0.4));
			float w = smoothstep(0.44, 0.62, v * 0.55 + v2 * 0.30 + texture(noise, wp.xz * 0.031 + 0.21).r * 0.30 - 0.02 - 0.16 * trod);
			w *= 1.0 - 0.72 * trod;
			vec3 gr = dec(texture(tex, vec3(UV / size[7] * 1.13, 7.0)).rgb);
			gr = mix(gr, vec3(dot(gr, vec3(0.30, 0.59, 0.11))) * vec3(0.84, 1.02, 0.62), 0.74) * 0.80;
			earth = mix(earth * vec3(0.96, 0.97, 1.0), mix(gr * 0.80, earth * vec3(0.92, 0.98, 0.80), 0.40), w * 0.85);
		}
		if (lawn > 0.01) {
			if (l == 8) base = dec(texture(tex, vec3(UV / size[7], 7.0)).rgb);
			base = mix(base, vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(0.90, 1.08, 0.58), 0.38) * vec3(0.66, 0.78, 0.68);
		}
		base = mix(earth, base, lawn);
	}
	if (beside.r < 0.75) {
		// the strip of concrete that keeps the rain off the foot of a house: cast by hand, cracked across every few metres
		float d = (beside.r * 255.0 - 128.0) / 64.0 + (v2 - 0.5) * 0.05;
		float w_ = max(fwidth(d), 0.004);
		float on = 1.0 - smoothstep(-w_, w_, d);
		vec3 cast = dec(texture(tex, vec3(UV / size[9], 9.0)).rgb);
		cast = mix(cast, vec3(dot(cast, vec3(0.33))), 0.35) * (0.62 + 0.30 * v2) * vec3(1.0, 0.985, 0.95);
		base = mix(base, cast, on);
		base *= 1.0 - 0.30 * smoothstep(0.03 + w_, 0.0, abs(d - 0.02));
	}
	// asphalt as the photographs have it: a cool, even grey, whatever the picture of its stones was like
	// (the old asphalt's cracks are there to be seen underfoot, not to rule the street)
	// (v164: nor are there clouds of dark in it: what is broader than a hand is evened out, the grains and the cracks stay)
	if (l < 2 && !roof) {
		vec3 even = dec(textureLod(tex, vec3(UV / size[l], float(l)), 9.0).rgb);
		base *= mix(vec3(1.0), even / max(dec(texture(tex, vec3(UV / size[l], float(l)), 5.0).rgb), vec3(0.004)), 0.85);
		if (l == 1) base = mix(base, even, 0.45);
	}
	if (l < 4 && !roof) base = mix(base, vec3(dot(base, vec3(0.30, 0.59, 0.11))) * vec3(0.90, 0.99, 1.13), 0.85) * 0.84;
	if (roof) {
		base = rusted(base, v);
	}
	// asphalt is an even grey; earth, grass and paving are blotched
	base *= l < 2 && !roof ? (0.93 + 0.14 * v) * (0.95 + 0.10 * v2) : (0.80 + 0.40 * v) * (0.88 + 0.24 * v2);
	bool flat_ = nw.y > (roof ? 0.12 : 0.6);
	float sun = texture(sun_map, m, flat_ || roof ? 0.0 : 2.2).r;          // (an upright kerb stands over one line of the map: finer spots of sun would run down it as bars)
	if (turned > 0.0) sun = mix(sun, roof || !flat_ ? sun_in_air(wp, nw, CAMERA_POSITION_WORLD) : sun_on_ground(wp, CAMERA_POSITION_WORLD), turned);
	vec2 a = texture(amb_map, l == 10 && !flat_ && !roof ? m + nw.xz * 0.7 / area.zw : m).rg;      // (a kerb's face has the light of the road before it, not of the line it stands on)
	if (l == 10 && !roof) a = max(a, textureLod(amb_map, m, 1.7).rg * 0.94);      // (its own thin line in the map is darker than the stone is)
	a *= a * 2.0;
	a.r = corner(a.r);
	vec3 look = CAMERA_POSITION_WORLD - wp;
	float d = length(look);
	look /= d;
	vec3 cs = vec3(1.0, 1.0, 0.0);
	float micro = 1.0;
	if (!roof) {
		// the edges of the leaves' shade are finer than the map
		float edge = flat_ ? 4.0 * sun * (1.0 - sun) * clamp(1.6 - d / 45.0, 0.0, 1.0) : 0.0;
		// (v164: a slope the sun strikes at a slant is evenly less bright: there are no leaves there, and no spots)
		if (edge > 0.02 && turned <= 0.0) edge *= smoothstep(0.06, 0.24, max(abs(texture(sun_map, m + vec2(0.9, 0.5) / area.zw).r - sun), abs(texture(sun_map, m - vec2(0.9, 0.5) / area.zw).r - sun)));
		if (edge > 0.02) {
			// (round soft spots, as the sun makes through leaves, not the ragged edge of the noise itself)
			float f = textureLod(noise, wp.xz * 0.61 + 0.37, 3.0).r * 0.65 + textureLod(noise, wp.zx * 1.37 + 0.11, 2.5).r * 0.35;
			sun = mix(sun, smoothstep(0.30, 0.70, sun + (f - 0.5) * 1.9), edge * 0.9);
		}
		micro = mix(1.0, t.a * 2.0, clamp(1.3 - d / 60.0, 0.0, 1.0));
		if (d < 140.0) cs = car_shade(wp);
	}
	if (l == 10 && !roof) {
		// kerb stones: pale cast concrete a metre long, laid with open joints, each a little different, worn at the
		// upper edge and brown with dust where it meets the road
		float at = UV.x;
		float w_ = fwidth(at);
		float j = abs(fract(at + 0.5) - 0.5);
		float near = clamp(1.25 - w_ * 5.0, 0.0, 1.0);
		float stone = fract(sin(floor(at) * 12.9898 + floor(wp.x * 0.05) * 3.1) * 43758.5453);
		base = mix(base, vec3(dot(base, vec3(0.33))), 0.6) * vec3(0.72, 0.71, 0.68) * (0.84 + 0.32 * mix(0.5, stone, near));
		base *= 1.0 - 0.72 * near * (1.0 - smoothstep(0.006, 0.013 + w_, j));
		if (flat_) base *= 1.0 + 0.30 * (1.0 - smoothstep(0.012, 0.034, UV.y));
		else base = mix(vec3(0.200, 0.172, 0.132) * (0.8 + 0.4 * v2), base * 0.94, smoothstep(0.0, 0.10, UV.y - 0.03 - 0.07 * v2));
	}
	if (!flat_) {
		float nl = max(dot(nw, to_sun), 0.0) / to_sun.y;
		sun *= nl;
		a *= 0.72;
		micro = 1.0;
	}
	sun *= cs.x;
	a *= cs.y;
	if (roof && !FRONT_FACING) {
		// the boards under the eaves, seen from the street
		base = vec3(0.150, 0.112, 0.078) * (0.75 + 0.5 * v2);
		sun = 0.05;
		a.r = 0.24 + 0.20 * a.r;
	}
	if (wet > 0.0 && flat_) base *= mix(1.0, 0.60, wet);
	vec3 col = base * (sun_c * (sun * micro) + sky_c * a.r + thrown() * cs.y + lamp_c * a.g + vec3(1.0, 0.93, 0.80) * (cs.z * head_lamps));
	if (flat_ && !roof) {
		float gl = l < 4 ? 0.035 : (l == 13 || l == 14 || l == 15) ? 0.06 : l == 17 ? 0.55 : 0.0;
		vec3 up = nw;
		if (l == 17) {
			vec2 r = texture(noise, wp.xz * 0.35 + TIME * vec2(0.021, 0.013)).rg - texture(noise, wp.zx * 0.41 - TIME * vec2(0.017, 0.011)).rg;
			up = normalize(vec3(r.x * 0.22, 1.0, r.y * 0.22));
		}
		if (wet > 0.0 && l != 7 && l != 8) {
			float pud = smoothstep(0.50, 0.66, v2 * 0.55 + v * 0.45 + wet * 0.16);
			if (mirrored) pud = 0.0;
			gl = max(gl, wet * mix(0.10, 0.75, pud));
			up = normalize(mix(vec3((t.a - 0.5) * 0.10, 1.0, (0.5 - t.a) * 0.08), nw, pud));
		}
		if (gl > 0.0) {
			float fr = gl * (0.10 + 0.90 * pow(1.0 - max(dot(look, up), 0.0), 4.0));
			vec3 rd = reflect(-look, up);
			col = mix(col, sky_of(rd) * min(a.r * 1.2, 1.0) + lamp_c * a.g * 0.10, min(fr, 0.9));
			float h = max(dot(normalize(look + to_sun), up), 0.0);
			col += sun_c * (sun * gl * pow(h, l == 17 ? 420.0 : 90.0) * (l == 17 ? 9.0 : 1.3));
		}
	}
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
