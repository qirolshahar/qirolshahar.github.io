shader_type spatial;
// A ribbed turquoise dome: glazed tile ribs radiating from the top, a band of cobalt calligraphy-like
// panels at the base. y up; UV and UV2.x hold where the point is from the dome's own centre (scripts/landmarks.gd).
render_mode cull_back;

uniform vec3 tile : source_color = vec3(0.12, 0.62, 0.7);
uniform int ribs = 32;
uniform float night = 0.0;

varying vec3 lp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	lp = vec3(UV.x, UV2.x, UV.y);
}

void fragment() {
	float a = atan(lp.z, lp.x);
	float h = lp.y / max(length(lp), 0.001);       // -1..1 up the sphere
	float rib = abs(fract(a / 6.2831853 * float(ribs)) - 0.5) * 2.0;
	vec3 col = tile * (0.78 + 0.32 * smoothstep(0.0, 1.0, rib));
	// thin light lines in the grooves between the ribs
	col = mix(vec3(0.85, 0.85, 0.78), col, smoothstep(0.0, 0.08, 1.0 - rib));
	// small glaze variation tile by tile
	col *= 0.92 + 0.12 * hash(floor(vec2(a * 14.0, h * 30.0)));
	// the band at the base: cobalt with white and ochre lines
	float band = smoothstep(0.02, 0.05, h) * (1.0 - smoothstep(0.2, 0.23, h));
	vec3 bcol = vec3(0.05, 0.13, 0.4);
	float letters = step(0.55, hash(floor(vec2(a * 24.0, h * 40.0)))) * step(0.06, h) * step(h, 0.19);
	bcol = mix(bcol, vec3(0.9, 0.88, 0.8), letters * 0.8);
	col = mix(col, bcol, band);
	ALBEDO = col;
	EMISSION = col * night * 0.3;
	ROUGHNESS = 0.2;
	SPECULAR = 0.75;
}
