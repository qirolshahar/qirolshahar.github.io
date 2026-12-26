shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// The machines of the motorway test (tools/crash_zone/machines.py): colour and nook shade at every corner, chips and rust from
// photographs, worn where edges stick out. UV2: how much an edge, and what it is made of.
uniform sampler2D chips : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float glow = 2.2;

void fragment() {
	int kind = int(UV2.y + 0.5);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float ao = COLOR.a;
	vec3 t = texture(chips, UV * 0.55).rgb;
	vec3 u = texture(chips, UV.yx * 0.17 + 0.31).rgb;
	vec3 r = texture(rust, UV * 0.42).rgb;
	float brown = clamp((r.r - r.b) * 1.7 - 0.12, 0.0, 1.0);
	float dirt = 0.80 + 0.40 * (t.g * 0.55 + u.g * 0.45);
	float edge = smoothstep(0.35, 0.85, UV2.x * 0.75 + (t.g - 0.5) * 1.3 + brown * 0.35);
	ROUGHNESS = 0.62;
	METALLIC = 0.0;
	SPECULAR = 0.4;
	if (kind == 3) {                                   // orange with black slanting bars
		float s = fract((UV.x + UV.y) / 0.40);
		float w = fwidth((UV.x + UV.y) / 0.40);
		base = mix(base, vec3(0.018), smoothstep(0.5 - w, 0.5 + w, s) * (1.0 - smoothstep(1.0 - w, 1.0, s)));
	}
	if (kind == 0 || kind == 3) {
		float worn = clamp(max(smoothstep(0.30, 0.65, t.r + 0.5 * u.r), edge * 0.85) + 0.25 * brown * (1.0 - ao), 0.0, 1.0);
		vec3 under = mix(vec3(0.16, 0.155, 0.15), vec3(0.17, 0.072, 0.030), brown);
		base = mix(base * dirt, under, worn);
		base = mix(base, base * vec3(0.72, 0.60, 0.48), 0.55 * brown * smoothstep(0.35, 0.8, u.g));
		ROUGHNESS = mix(0.50 + 0.25 * t.b, 0.66, worn);
		METALLIC = 0.35 * worn * (1.0 - brown);
	} else if (kind == 1) {                            // forged and rolled steel
		base = mix(base * dirt * mix(1.0, 2.6, edge), vec3(0.15, 0.066, 0.030), 0.42 * brown);
		ROUGHNESS = 0.46 + 0.24 * t.b + 0.15 * brown - 0.12 * edge;
		METALLIC = 0.55 * (1.0 - 0.7 * brown);
	} else if (kind == 2) {
		base *= 0.72 + 0.56 * (t.g * 0.4 + u.g * 0.6);
		base = mix(base, base * vec3(0.55, 0.50, 0.44), 0.5 * (1.0 - ao));
		ROUGHNESS = 0.93;
		SPECULAR = 0.2;
	} else if (kind == 5) {
		ROUGHNESS = 0.07;
		SPECULAR = 0.75;
	} else if (kind == 6) {
		base *= 0.88 + 0.24 * u.g;
		base = mix(base, base * vec3(0.70, 0.64, 0.56), 0.5 * smoothstep(0.55, 0.9, u.g) + 0.25 * brown * (1.0 - ao));
		ROUGHNESS = 0.55;
	}
	ALBEDO = base * mix(0.45, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	if (kind == 4) {
		ALBEDO = vec3(0.0);
		EMISSION = base * glow;
	}
}
