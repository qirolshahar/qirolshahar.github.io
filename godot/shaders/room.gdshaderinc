// The rooms: everything in them is lit beforehand in Blender (tools/rooms). Two sets of light: the day through the windows
// and the lamps; what shiny things reflect comes from a round picture taken in the middle of each room.
#include "res://shaders/sam_air.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;     // rgb: colour, a: roughness
uniform sampler2DArray rel : filter_linear_mipmap_anisotropic, repeat_enable;     // a, g: relief, r: metal, b: holes
#include "res://shaders/room_look.gdshaderinc"
uniform vec4 feet[6];                                 // people: where they stand and how wide their shade is
varying vec3 lp;                                      // place, eye and normal in the building's own frame
varying flat vec3 le;
varying vec3 ln;
varying vec3 l_day;
varying vec3 l_lamp;
varying float gloss;
varying flat float zm;
varying vec4 tint;

vec4 halves(vec2 v) { return vec4(unpackHalf2x16(floatBitsToUint(v.x)), unpackHalf2x16(floatBitsToUint(v.y))); }
#define ROOM_VERTEX lp = VERTEX; ln = NORMAL; le = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; { vec4 c0 = halves(CUSTOM0.xy), c1 = halves(CUSTOM1.xy); l_day = c0.rgb; gloss = c0.a; l_lamp = c1.rgb; zm = c1.a; } tint = COLOR;
vec4 room_colour(vec2 uv, vec3 day, vec3 lamp, bool front, float clear, out float holes) {
	vec4 t = texture(tex, vec3(uv, floor(tint.a * 255.0 + 0.5)));
	vec4 m = texture(rel, vec3(uv, floor(tint.a * 255.0 + 0.5))).agrb;      // stored as metal, y, holes, x
	holes = m.a;
	vec3 base = dec(t.rgb) * dec(tint.rgb);
	float z = floor(zm + 0.01);
	float metal = m.b * (zm - z) * 2.0;
	vec3 n = normalize(ln) * (front ? 1.0 : -1.0);
	vec3 v = normalize(le - lp);
	vec3 px = dFdx(lp), py = dFdy(lp);
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec2 b = (m.rg - 0.50196) * 2.0;
	vec3 tu = cross(py, n) * ux.x + cross(n, px) * uy.x, tv = cross(py, n) * ux.y + cross(n, px) * uy.y;
	float s = inversesqrt(max(max(dot(tu, tu), dot(tv, tv)), 1e-20));
	vec3 nm = normalize(n * sqrt(max(1.0 - dot(b, b), 0.05)) + tu * s * b.x - tv * s * b.y);
	vec3 light = day * day_k + lamp * lamp_k;
	// fine relief: light comes mostly from the middle of the room and from above
	vec3 to = normalize(zone_eye[int(z)] + vec3(0.0, 0.6, 0.0) - lp);
	light *= clamp(1.0 + 0.9 * dot(nm - n, to), 0.35, 1.7);
	if (n.y > 0.7) {
		for (int i = 0; i < 6; i++) {
			vec3 d = lp - feet[i].xyz;
			if (feet[i].w > 0.0 && abs(d.y) < 0.35) light *= 1.0 - 0.62 * exp(-dot(d.xz, d.xz) / (feet[i].w * feet[i].w));
		}
	}
	// relief finer than a pixel makes a surface duller
	vec3 dn = fwidth(nm);
	float rough = clamp(sqrt(sqrt(pow(t.a * gloss, 4.0) + min(dot(dn, dn) * 0.03, 0.1))), 0.03, 1.0);
	float nv = max(dot(nm, v), 0.0);
	vec3 f0 = mix(vec3(0.04), base, metal);
	// how much a surface of this roughness gives back at this angle (Karis' fit)
	vec4 q = rough * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
	float a4 = min(q.x * q.x, exp2(-9.28 * nv)) * q.x + q.y;
	vec3 fr = max(f0 * (-1.04 * a4 + q.z) + 1.04 * a4 + q.w, vec3(0.0));
	vec3 r = reflect(-v, normalize(n * 0.35 + nm * 0.65));
	// a ray that the relief turns into the surface itself sees nothing bright
	float ho = dot(r, n);
	r += n * max(0.0, 0.03 - ho);
	ho = clamp(1.0 + 1.6 * ho, 0.0, 1.0);
	fr *= ho * ho;
	float shade = clamp(dot(light, vec3(0.3, 0.55, 0.15)) / (typ * 0.45), 0.0, 1.0);
	// what stands in deep shade cannot see the bright window it would mirror
	vec3 seen_ = mirror(lp, r, int(z), rough) * mix(shade * shade, 1.0, 0.05 + 0.6 * metal);
	seen_ /= 1.0 + dot(seen_, vec3(0.3, 0.55, 0.15)) / (typ * 14.0);
	vec3 col = base * (1.0 - metal) * light * clear + seen_ * fr;
	return vec4(col, clamp(clear + max(fr.r, max(fr.g, fr.b)) * 0.9, 0.0, 1.0));
}
// light kept in corners runs far off at the rim of slivers narrower than a pixel
vec3 kept(vec3 l) { return max(l, fwidth(l) * 0.4); }
