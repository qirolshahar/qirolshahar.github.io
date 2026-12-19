shader_type spatial;
// Buildings: plain parts carry their colour in the vertex colour (linear) and a mask in UV.x:
// 1 = facade frame (takes the building's main colour), 0.5 = metal fins / mullions (accent colour), 0 = as is.
// Each building's colours come from the MultiMesh custom data: rgb main colour, a = accent shade.
render_mode cull_back;

uniform sampler2D skyline : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rooms : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_detail : filter_linear_mipmap, repeat_enable;
uniform float night;
varying vec4 tint;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	tint = INSTANCE_CUSTOM;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
		// weathered render: soot and damp patches, darker near the pavement, rain streaks down the face
		vec2 fp = vec2(wpos.x + wpos.z, wpos.y);
		float patches = noise(fp * 0.09) * 0.6 + noise(fp * 0.33) * 0.4;
		float streak = noise(vec2(fp.x * 1.7, fp.y * 0.05));
		c = tint.rgb * 0.92 * (0.84 + 0.22 * patches) * (0.8 + 0.2 * smoothstep(0.0, 7.0, wpos.y))
			* (1.0 - 0.1 * smoothstep(0.6, 0.9, streak));
		float patina=texture(wall_detail,fp*vec2(0.47,0.054)).r;
		float fine=texture(wall_detail,fp*0.26).r;
		vec2 joint=abs(fract(fp/vec2(1.2,0.65)+0.5)-0.5)*vec2(1.2,0.65);
		float reveal=(1.0-smoothstep(0.002,0.013,min(joint.x,joint.y)))*(1.0-smoothstep(15.0,52.0,length(VERTEX)));
		c*=0.69+0.34*patina+0.25*fine-0.34*reveal;
		rough=clamp(0.61+fine*0.28+0.1*reveal,0.35,0.99);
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
		vec2 meter=vec2(wpos.x+wpos.z,wpos.y);
		vec2 cells=meter/vec2(1.65,3.28);
		vec2 tile=fract(cells);
		float seed=hash(floor(cells));
		vec3 r=reflect(-wv,normalize(wn+vec3(0.014,0.009,-0.014)*(seed-0.5)));
		vec2 sky_uv=vec2(atan(r.x,-r.z)/6.283185+0.5,0.5-asin(clamp(r.y,-1.0,1.0))/3.141593);
		vec3 city=textureLod(skyline,sky_uv,1.6).rgb;
		vec2 parallax=vec2(wv.x+wv.z,wv.y)/max(0.32,dot(wv,wn));
		room=mix(room,texture(rooms,meter/vec2(20.0,-10.0)+0.046*parallax).rgb,0.5);
		float shade=smoothstep(0.018,0.045,min(min(tile.x,1.0-tile.x),min(tile.y,1.0-tile.y)));
		emis=mix(room*(0.18+seed*0.2),mix(sky_refl(r),city,0.79),fres)*mix(0.24,0.75,shade);
		emis*=1.0-0.86*night;
		emis+=night*shade*smoothstep(0.66,0.74,seed)*mix(vec3(0.36,0.19,0.083),vec3(0.28,0.315,0.34),step(0.91,seed))*(0.27+room);
		c = vec3(0.02, 0.025, 0.03);
		rough = 0.05;
		metal = 0.2;
	}
	ALBEDO = c;
	EMISSION = emis;
	ROUGHNESS = rough;
	METALLIC = metal;
}
