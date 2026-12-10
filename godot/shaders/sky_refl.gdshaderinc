// What a city window mirrors: the sky, a skyline of buildings across the street, and the street below.
float sr_hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

vec3 sky_refl(vec3 d) {
	float t = clamp(d.y * 1.4 + 0.25, 0.0, 1.0);
	vec3 s = mix(vec3(0.64, 0.7, 0.74), vec3(0.3, 0.48, 0.74), t);
	// a skyline: blocks of different heights around the horizon
	float az = atan(d.z, d.x) * 9.0;
	float cell = floor(az);
	float h = 0.06 + 0.42 * sr_hash(cell) * sr_hash(cell + 7.3);
	if (d.y < h) {
		float k = sr_hash(cell + 3.1);
		vec3 bc = mix(vec3(0.2, 0.22, 0.25), vec3(0.42, 0.38, 0.33), k);
		// rows of windows on the mirrored building
		vec2 g = vec2(fract(az * 2.0), fract(d.y * 9.0));
		float wmask = step(0.25, g.x) * step(0.35, g.y);
		bc = mix(bc, bc * 0.55 + vec3(0.04, 0.06, 0.08), wmask);
		// edges of neighbouring blocks
		bc *= 0.8 + 0.2 * step(0.06, fract(az));
		s = bc;
	}
	// the street
	return mix(vec3(0.14, 0.14, 0.15), s, smoothstep(-0.12, -0.02, d.y));
}
