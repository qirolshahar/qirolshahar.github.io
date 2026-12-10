shader_type spatial;
// Buildings: plain parts carry their colour in the vertex colour (linear) and a mask in UV.x:
// 1 = facade frame (takes the building's main colour), 0.5 = metal fins / mullions (accent colour), 0 = as is.
// Each building's colours come from the MultiMesh custom data: rgb main colour, a = accent shade.
render_mode cull_back;

varying vec4 tint;

void vertex() {
	tint = INSTANCE_CUSTOM;
}


#include "res://shaders/sky_refl.gdshaderinc"

void fragment() {
	vec3 base = COLOR.rgb;
	float m = UV.x;
	vec3 c = base;
	float rough = 0.8;
	float metal = 0.0;
	vec3 emis = vec3(0.0);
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
		// glass: a dark sheet; the dim room behind and the mirrored sky are added as light of their own
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		vec3 wv = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		float fres = 0.18 + 0.82 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		vec3 room = mix(vec3(0.05, 0.05, 0.05), tint.rgb * 0.12, 0.3);
		emis = mix(room, sky_refl(reflect(-wv, wn)) * 0.7, fres);
		c = vec3(0.02, 0.025, 0.03);
		rough = 0.05;
		metal = 0.2;
	}
	ALBEDO = c;
	EMISSION = emis;
	ROUGHNESS = rough;
	METALLIC = metal;
}
