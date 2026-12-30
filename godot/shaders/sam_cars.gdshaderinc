// the shade of the nearest cars on the ground, and their headlights (as on the mountain road)
uniform int cars = 0;
uniform mat4 car_in[4];
uniform vec4 car_box[4];                              // half width, half length, height, how much of its shade is laid here (the rest by its sheet)
uniform float head_lamps = 0.0;
vec3 car_shade(vec3 p) {
	float sun = 1.0;
	float sk = 1.0;
	float beam = 0.0;
	for (int i = 0; i < cars; i++) {
		vec3 q = (car_in[i] * vec4(p, 1.0)).xyz;
		vec4 b = car_box[i];
		float on = b.w;
		b.w = 0.17;                                   // how far its underside is up
		vec2 e = max(abs(q.xz) - b.xy, 0.0);
		float near = dot(e, e);
		float deep = clamp(min(b.x - abs(q.x), b.y - abs(q.z)) / 0.4, 0.0, 1.0);
		sk *= 1.0 - on * exp(-near * 7.0) * (0.58 + 0.38 * deep);
		float ahead = q.z - b.y + 0.3;
		if (head_lamps > 0.0 && ahead > 0.0 && ahead < 60.0) {
			float wide = 0.55 + ahead * 0.16;
			float l = (abs(q.x) - b.x * 0.72) / wide;
			beam += exp(-l * l) * smoothstep(0.6, 6.5, ahead) * exp(-ahead / 15.0);
		}
		if (near < 16.0) {
			vec3 d = mat3(car_in[i]) * to_sun;
			vec3 inv = 1.0 / (d + vec3(1e-5));
			vec3 lo = vec3(-b.x, b.w, -b.y), hi = vec3(b.x, b.z * 0.62, b.y);
			vec3 t0 = (lo - q) * inv, t1 = (hi - q) * inv;
			vec3 a = min(t0, t1), c = max(t0, t1);
			float n = max(max(a.x, a.y), max(a.z, 0.0)), f = min(c.x, min(c.y, c.z));
			float s = smoothstep(0.0, 0.10 + 0.05 * n, f - n);
			lo = vec3(-b.x * 0.80, b.z * 0.5, -b.y * 0.62); hi = vec3(b.x * 0.80, b.z, b.y * 0.38);
			t0 = (lo - q) * inv; t1 = (hi - q) * inv;
			a = min(t0, t1); c = max(t0, t1);
			n = max(max(a.x, a.y), max(a.z, 0.0)); f = min(c.x, min(c.y, c.z));
			s = max(s, smoothstep(0.0, 0.14 + 0.05 * n, f - n));
			sun *= 1.0 - s * on;
		}
	}
	return vec3(sun, sk, beam);
}
