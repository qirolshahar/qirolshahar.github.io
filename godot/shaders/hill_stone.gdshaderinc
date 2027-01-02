// The mountain's own ground, close by and far off alike: dry earth with pebbles where it is flat, loose stone on the
// slopes, bare rock where it is steep. Three scans (tools/pass; their colour over its own mean), each laid from the side
// it is seen from, so that no slope is smeared.
uniform sampler2DArray stone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray stone_n : filter_linear_mipmap_anisotropic, repeat_enable;
#define NOISE_HERE
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
vec3 rel_of(vec2 uv, float layer) { vec3 t = texture(stone, vec3(uv, layer)).rgb; return t * t * 4.0; }
vec2 lean_of(vec2 uv, float layer) { return texture(stone_n, vec3(uv, layer)).rg * 2.0 - 1.0; }
void stones(vec3 p, vec3 n, out vec3 alb, out vec3 nn) {
	float v = (texture(noise, p.xz / 143.0).r - 0.5) * 0.7 + (texture(noise, p.zx / 31.0 + 0.2).g - 0.5) * 0.45;      // about -0.3..0.3
	float up = n.y + v * 0.30;
	float w2 = smoothstep(0.84, 0.66, up);
	float w1 = smoothstep(0.965, 0.89, up) * (1.0 - w2);
	float w0 = 1.0 - w1 - w2;
	alb = vec3(0.0);
	vec3 d = vec3(0.0);
	if (w0 > 0.0) {
		vec2 uv = p.xz / 3.1;
		vec3 r = rel_of(uv, 0.0);
		vec2 l = lean_of(uv, 0.0);
		float g = smoothstep(-0.10, 0.22, v + (r.g - 1.0) * 0.16);
		vec3 grass = mix(vec3(0.225, 0.182, 0.092), vec3(0.120, 0.122, 0.052), smoothstep(0.10, 0.34, v)) * (0.45 + 0.55 * r.g);
		alb += w0 * mix(vec3(0.215, 0.163, 0.100) * r, grass, g * 0.75);
		d += w0 * vec3(l.x, 0.0, -l.y);
	}
	if (w1 > 0.0) {
		vec2 uv = p.zx / 3.7;
		vec2 l = lean_of(uv, 1.0);
		alb += w1 * vec3(0.205, 0.168, 0.122) * rel_of(uv, 1.0);
		d += w1 * vec3(-l.y, 0.0, l.x) * 1.2;
	}
	if (w2 > 0.0) {
		float k = smoothstep(-0.14, 0.14, abs(n.x) - abs(n.z));
		vec3 c = vec3(0.0);
		if (k < 1.0) {
			vec2 uv = vec2(p.x, -p.y) / 7.3;
			vec2 l = lean_of(uv, 2.0);
			c += (1.0 - k) * mix(rel_of(uv, 2.0), rel_of(vec2(-uv.y, uv.x) / 2.7 + 0.3, 2.0), 0.45);
			d += w2 * (1.0 - k) * vec3(l.x, l.y, 0.0) * 1.5;
		}
		if (k > 0.0) {
			vec2 uv = vec2(p.z, -p.y) / 7.3;
			vec2 l = lean_of(uv, 2.0);
			c += k * mix(rel_of(uv, 2.0), rel_of(vec2(-uv.y, uv.x) / 2.7 + 0.3, 2.0), 0.45);
			d += w2 * k * vec3(0.0, l.y, l.x) * 1.5;
		}
		alb += w2 * vec3(0.198, 0.152, 0.110) * c;
	}
	nn = normalize(n + d);
}
// how much more or less sun the stone's own relief takes than the slope it lies on
float relief(vec3 n, vec3 nn) { return clamp(max(dot(nn, to_sun), 0.0) / max(dot(n, to_sun), 0.28), 0.0, 2.2); }
