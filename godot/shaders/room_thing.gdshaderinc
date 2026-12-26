#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/room_look.gdshaderinc"
uniform mat4 to_room;                                 // from the world into the building's frame
varying vec3 lp;
varying vec3 ln;
varying vec3 op;                                      // place on the thing itself, for the brushing of its steel
varying flat vec3 le;
varying flat int zone;
void vertex() {
	lp = (to_room * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ln = mat3(to_room) * mat3(MODEL_MATRIX) * NORMAL;
	le = (to_room * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	op = VERTEX;
	vec3 m = (to_room * MODEL_MATRIX * vec4(VERTEX + NORMAL * 0.12, 1.0)).xyz;
	zone = 0;
	float best = 1e9;
	for (int i = 0; i < 14; i++) {
		if (zone_hi[i].x <= zone_lo[i].x) continue;
		vec3 o = max(max(zone_lo[i] - m, m - zone_hi[i]), vec3(0.0));
		vec3 s = zone_hi[i] - zone_lo[i];
		float d = dot(o, o) * 100.0 + s.x * s.y * s.z * 1e-5;      // the smallest room it is in
		if (d < best) { best = d; zone = i; }
	}
}
float hash1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float grain(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash1(i), hash1(i + vec2(1, 0)), f.x), mix(hash1(i + vec2(0, 1)), hash1(i + vec2(1, 1)), f.x), f.y); }
vec4 thing(vec3 base, float kind, bool front, float clear) {
	if (kind > 0.3 && kind < 0.5) return vec4(pow(base, vec3(1.1)) * 1.6, 1.0);        // lit from inside
	bool steel = kind > 0.5 && kind < 0.7, paint = kind > 0.7 && kind < 0.9, glass = kind < 0.1;
	vec3 n = normalize(ln) * (front ? 1.0 : -1.0), v = normalize(le - lp);
	float metal = steel ? 0.94 : 0.0, rough = steel ? 0.24 : paint ? 0.38 : glass ? 0.04 : 0.72;
	vec3 nm = n;
	if (steel) {                                                             // brushed: fine lines along its longer way
		float w = clamp(1.0 - fwidth(op.y) * 90.0, 0.0, 1.0);
		float g = grain(vec2(op.x + op.z, 0.0) * 3.0 + vec2(0.0, op.y * 420.0)) - 0.5;
		nm = normalize(n + vec3(0.0, g * 0.10 * w, 0.0));
		rough += 0.10 * (grain(op.xy * 7.0 + op.zz * 5.0) - 0.5);
		base *= 1.0 + 0.10 * g * w;
	}
	float nv = max(dot(nm, v), 0.0);
	// what falls on it: the room's picture, very soft, in the direction it faces
	float up = clamp((lp.y - zone_lo[zone].y) * 1.6, 0.0, 1.0);
	vec3 light = (textureLod(refl_day, pano(n, zone), 6.0).rgb * day_k + textureLod(refl_lamp, pano(n, zone), 6.0).rgb * lamp_k) * mix(0.72, 1.0, up);
	vec3 f0 = mix(vec3(0.04), base, metal);
	vec4 q = rough * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
	float a4 = min(q.x * q.x, exp2(-9.28 * nv)) * q.x + q.y;
	vec3 fr = max(f0 * (-1.04 * a4 + q.z) + 1.04 * a4 + q.w, vec3(0.0));
	vec3 r = reflect(-v, nm);
	float ho = dot(r, n);
	r += n * max(0.0, 0.03 - ho);
	vec3 s = mirror(lp, r, zone, rough) * mix(0.75, 1.0, up);
	s /= 1.0 + dot(s, vec3(0.3, 0.55, 0.15)) / (typ * 14.0);
	return vec4(base * (1.0 - metal) * light * clear + s * fr, clamp(clear + max(fr.r, max(fr.g, fr.b)) * 0.9, 0.0, 1.0));
}
