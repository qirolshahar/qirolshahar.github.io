shader_type spatial;
// Buildings: plain parts carry their colour in the vertex colour (linear) and a mask in UV.x:
// 1 = facade frame (takes the building's main colour), 0.5 = metal fins / mullions (accent colour), 0 = as is.
// Each building's colours come from the MultiMesh custom data: rgb main colour, a = accent shade.
render_mode cull_back;

varying vec4 tint;

void vertex() {
	tint = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float m = UV.x;
	vec3 c = base;
	float rough = 0.8;
	float metal = 0.0;
	if (m > 0.75) {
		c = tint.rgb * 0.92;
		rough = 0.85;
	} else if (m > 0.37) {
		// accent: a deeper shade of the main colour, or anthracite / white trim
		vec3 shade = tint.rgb * 0.55;
		c = tint.a < 0.3 ? shade : (tint.a < 0.6 ? vec3(0.045) : mix(tint.rgb, vec3(0.8), 0.75));
		rough = 0.45;
		metal = 0.45;
	} else if (m > 0.12) {
		// windows: dark glass with a hint of the building's colour, glossy so it picks up the sky
		c = mix(vec3(0.03, 0.06, 0.09), tint.rgb * 0.25, 0.3);
		rough = 0.12;
		metal = 0.75;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
}
