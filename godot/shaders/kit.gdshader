shader_type spatial;
// Street furniture, shop shells and traffic lights in one draw instead of one per material: what a corner is made of is
// said by the alpha of its colour (StreetKit.MADE_OF): 1.0 concrete, rubber and plastic, 0.8 painted metal, 0.6 bare
// steel, 0.4 something lit from inside, 0.2 a lens of the traffic lights (UV.x says which lamp, the mast's own number
// which road it is for, `cols` what colour it is at the moment: TrafficSystem._update_lamps).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 cols[10] : source_color;
varying flat vec3 lamp;

void vertex() {
	lamp = vec3(0.0);
	if (COLOR.a < 0.3) {
		int k = int(UV.x + 0.5);
		int road = int(INSTANCE_CUSTOM.r + 0.5);
		// red, amber, green stop the cars of the mast's own road; the walker's lamps are for the road across it
		lamp = cols[clamp(k < 3 ? road * 5 + k : (1 - road) * 5 + k, 0, 9)].rgb;
	}
}

void fragment() {
	float kind = COLOR.a;
	if (kind < 0.5) {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
		EMISSION = kind < 0.3 ? lamp : COLOR.rgb;
	} else {
		ALBEDO = COLOR.rgb;
		SPECULAR = 0.5;
		ROUGHNESS = kind > 0.9 ? 0.88 : (kind > 0.7 ? 0.42 : 0.26);
		METALLIC = kind > 0.9 ? 0.0 : (kind > 0.7 ? 0.35 : 0.92);
	}
}
