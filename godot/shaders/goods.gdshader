shader_type spatial;
// Packaged goods on the shop shelves: each box, can or bottle gets a printed label drawn here (a colour field, a
// contrasting band, a round logo, lines of small print, a barcode-like strip), so a shelf reads as products without
// any texture. INSTANCE_CUSTOM: rgb = the pack's main colour, a = its design number (0..1).
render_mode cull_back;

uniform int shape = 0;   // 0 box, 1 can, 2 bottle

varying vec3 lp;
varying vec3 ln;
varying vec4 cust;

float hash(float x) { return fract(sin(x * 91.7) * 43758.5453); }

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	cust = INSTANCE_CUSTOM;
}

vec3 label(vec2 uv, vec3 base, float id) {
	vec3 accent = mix(vec3(1.0), vec3(1.0) - base, step(0.5, hash(id * 7.0)));
	accent = mix(accent, vec3(0.95, 0.8, 0.2), step(0.75, hash(id * 3.0)));
	vec3 col = base;
	// a band across, at a height that depends on the design
	float by = 0.45 + hash(id * 5.0) * 0.25;
	col = mix(col, accent, step(by, uv.y) * step(uv.y, by + 0.12));
	// the round logo
	vec2 lc = vec2(0.5, by + 0.06);
	float d = length((uv - lc) * vec2(1.0, 1.3));
	col = mix(col, vec3(0.97), smoothstep(0.17, 0.16, d));
	col = mix(col, base * 0.7, smoothstep(0.08, 0.07, d));
	// small print under it
	for (int i = 0; i < 3; i++) {
		float y = 0.14 + float(i) * 0.07;
		float len = 0.35 + hash(id * 11.0 + float(i)) * 0.4;
		float on = step(abs(uv.y - y), 0.018) * step(abs(uv.x - 0.5), len * 0.5);
		col = mix(col, mix(vec3(0.08), vec3(0.97), step(0.6, dot(base, vec3(0.33)))) , on * 0.8);
	}
	// the name: a thick bar of "letters" over the logo
	float ny = by + 0.2;
	float letters = step(0.35, fract(uv.x * 9.0 + id * 3.0));
	col = mix(col, accent * 0.9, step(abs(uv.y - ny), 0.045) * step(abs(uv.x - 0.5), 0.36) * letters);
	return col;
}

void fragment() {
	vec3 base = cust.rgb;
	float id = floor(cust.a * 64.0);
	vec3 col = base;
	float rough = 0.55;
	float metal = 0.0;
	if (shape == 0) {
		vec2 uv;
		if (abs(ln.x) > 0.5) {
			uv = vec2(lp.z * sign(ln.x) + 0.5, lp.y + 0.5);
			col = label(uv, base, id);
		} else if (abs(ln.z) > 0.5) {
			uv = vec2(-lp.x * sign(ln.z) + 0.5, lp.y + 0.5);
			col = label(uv, base, id) * 0.92;
		} else {
			col = base * 0.85;
		}
		rough = 0.6;
	} else {
		float a = atan(lp.z, lp.x) / 6.2831853 + 0.5;
		vec2 uv = vec2(fract(a * 2.0), lp.y + 0.5);
		if (abs(ln.y) > 0.5) {
			col = shape == 1 ? vec3(0.75) : base * 0.6;
			metal = shape == 1 ? 0.9 : 0.0;
			rough = 0.3;
		} else if (shape == 1) {
			// a can: the label all round, silver rims
			col = label(vec2(uv.x, (uv.y - 0.08) / 0.84), base, id);
			float rim = step(uv.y, 0.07) + step(0.93, uv.y);
			col = mix(col, vec3(0.78), rim);
			metal = mix(0.35, 0.9, rim);
			rough = 0.3;
		} else {
			// a bottle: coloured plastic, a paper label round the middle
			float lab = step(0.3, uv.y) * step(uv.y, 0.72);
			col = mix(base * 0.85, label(vec2(uv.x, (uv.y - 0.3) / 0.42), mix(vec3(0.96), base, 0.25), id), lab);
			rough = mix(0.15, 0.6, lab);
		}
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
}
