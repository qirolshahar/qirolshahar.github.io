shader_type spatial;
// Building walls. The mesh is a unit box (x,z -0.5..0.5, y 0..1) scaled per instance; INSTANCE_CUSTOM rgb is the
// colour and a the role: 0.1 the main mass (paints its window grid, which the 3D windows cover up close),
// 0.5 trim (bands, plinth, cornice, pilasters), 0.9 roof plant.
// kind: 0 render/plaster, 0.33 brick, 0.66 glass-and-panel office.
render_mode cull_back;

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_grain : filter_linear_mipmap, repeat_enable;
uniform float kind = 0.0;
uniform float floor_h = 3.1;
uniform float ground_h = 4.6;
uniform float bay = 3.6;
uniform vec2 win = vec2(1.8, 1.75);
uniform float sill = 0.85;
uniform vec3 frame_col : source_color = vec3(0.1);
uniform float detail_range = 140.0;
uniform float night = 0.0;
uniform bool use_facade_texture = false;
uniform sampler2D facade_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D facade_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D facade_emission : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 tile = vec2(13.2, 6.6);  // metres one photo tile covers
uniform float gloss = 0.0;            // share of the photo that is mirror glass
uniform bool more_lit = true;         // v74: rooms lit at random per window at night (false: the photo's own lights only)

varying vec2 m;       // metres along the face from its corner, metres up
varying float face_w;
varying float top;
varying float is_roof;
varying vec4 cust;
varying vec3 wpos;
varying flat float bid;     // one whole number per building block, so neighbours light different rooms

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 p = (VERTEX + vec3(0.5, 0.0, 0.5)) * sc;
	is_roof = NORMAL.y > 0.5 ? 1.0 : 0.0;
	if (abs(NORMAL.x) > 0.5) {
		m = vec2(NORMAL.x > 0.0 ? sc.z - p.z : p.z, p.y);
		face_w = sc.z;
	} else {
		m = vec2(NORMAL.z > 0.0 ? p.x : sc.x - p.x, p.y);
		face_w = sc.x;
	}
	if (is_roof > 0.5) m = p.xz;
	top = sc.y;
	cust = INSTANCE_CUSTOM;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 org = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	bid = floor(fract(sin(dot(floor(org.xz * 0.5), vec2(12.9898, 78.233))) * 43758.5453) * 97.0);
}


#include "res://shaders/sky_refl.gdshaderinc"

void fragment() {
	vec3 col = cust.rgb;
	float rough = 0.88;
	float metal = 0.0;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 emis = vec3(0.0);
	bool photo_wall = false;
	if (is_roof > 0.5) {
		col = vec3(0.30, 0.30, 0.31) * (0.85 + 0.3 * noise(m * 0.7));
		rough = 0.95;
	} else {
		// surface: render with soft blotches, brick courses, or smooth panels
		float fade = clamp(1.0 - dist / 160.0, 0.0, 1.0);
		if (kind < 0.2) {
			col *= 0.93 + 0.1 * noise(m * 1.3) + 0.04 * noise(m * 9.0) * fade;
		} else if (kind < 0.5 && cust.a < 0.3) {
			vec2 b = vec2(m.x / 0.25, m.y / 0.075);
			b.x += 0.5 * mod(floor(b.y), 2.0);
			vec2 f = fract(b);
			float mortar = (step(f.x, 0.06) + step(f.y, 0.14)) * fade;
			col *= 0.85 + 0.3 * hash(floor(b));
			col = mix(col, vec3(0.55, 0.52, 0.48), clamp(mortar, 0.0, 1.0) * 0.8);
		} else if (kind > 0.5 && cust.a < 0.3) {
			rough = 0.35;
			metal = 0.3;
		}
		// Photo facade (role 0.2): the photo from the top of the ground floor up, whole tiles of floors, starting at
		// each face's corner. The shopfronts (3D) cover the ground floor.
		if (use_facade_texture && cust.a > 0.15 && cust.a < 0.3) {
			photo_wall = true;
			if (m.y > ground_h) {
				vec2 uv = vec2(m.x / tile.x, 1.0 - (m.y - ground_h) / tile.y);
				vec3 ph = texture(facade_albedo, uv).rgb;
				col = ph * cust.rgb;
				NORMAL_MAP = texture(facade_normal, uv).rgb;
				NORMAL_MAP_DEPTH = 0.7;
				float lum = dot(ph, vec3(0.3, 0.59, 0.11));
				// dark parts of the photo are glass: they mirror the sky and the street
				float glass = clamp(gloss + (1.0 - smoothstep(0.08, 0.3, lum)) * 0.5, 0.0, 1.0);
				// Streaks below parapets and dust gathering beneath each sill.
				float course=fract((m.y-ground_h)/floor_h);
				float sill_dust=1.0-smoothstep(0.0,0.35,course);
				float runoff=noise(vec2(6.8*m.x+bid,0.29*m.y));
				float mineral=noise(m*vec2(0.39,0.083)+bid);
				float weathering=(sill_dust*0.14+0.10*mineral)*runoff;
				col*=1.0-weathering*(1.0-0.56*glass);
				rough = mix(0.85, 0.12, glass)+weathering*0.21;
				metal = 0.15 * glass;
				vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
				vec3 wv = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
				// clear glass gives back little head on: more than this lays a grey film over the photo
				float fres = 0.05 + 0.80 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
				vec2 bay_id=floor(vec2(m.x/bay,(m.y-ground_h)/floor_h));
				vec2 warp=vec2(hash(bay_id+bid),hash(bay_id+bid+8.7))-0.5;
				vec3 glass_n=normalize(wn+vec3(warp.x,warp.y,-warp.x)*0.028);
				vec3 reflected = reflect(-wv, glass_n);
				vec2 pano_uv = vec2(atan(reflected.x, -reflected.z) / 6.2831853 + 0.5,
					0.5 - asin(clamp(reflected.y, -1.0, 1.0)) / 3.1415927);
				vec3 opposite = textureLod(panorama, pano_uv, 1.8).rgb;
				float horizon = 1.0 - smoothstep(0.12, 0.69, abs(reflected.y));
				vec3 skyline = mix(sky_refl(reflected), opposite, horizon * 0.88);
				float shade = hash(floor(vec2(m.x / bay,(m.y-ground_h) / floor_h)) + bid);
				col *= mix(1.0, 0.80 + 0.28 * shade, glass);
				emis += skyline * fres * glass * 0.69 * (1.0 - night * 0.88);
				vec3 fe = texture(facade_emission, uv).rgb;
				if (more_lit && night > 0.01) {
					// v74: the photo repeats, so the same windows would be lit in every tile. Cut it into rooms
					// (about a window bay by a storey) and decide per room, per building: a few of the photo's lit
					// rooms go dark, and about half of the dark glass gets its own lamp - warm, office-white or
					// the blue of a TV - so a night block reads as lived in, not as one pattern stamped over.
					vec2 cells = max(floor(tile / vec2(bay, floor_h) + 0.5), vec2(1.0));
					vec2 cq = vec2(uv.x, (m.y - ground_h) / tile.y) * cells;
					vec2 cid = floor(cq) + vec2(bid, floor(bid * 1.37));
					vec2 cf = fract(cq);
					float on = step(0.2, hash(cid + 5.1)) * (0.75 + 0.5 * hash(cid + 2.3));
					emis += fe * (0.03 + night * 0.9 * on);
					float hc = hash(cid);
					// decide from the photo blurred to room size (a low mip), so a lamp fills its pane evenly
					// instead of following every speck of the photo
					float fl = dot(textureLod(facade_emission, uv, 4.0).rgb, vec3(0.333));
					float lumb = dot(textureLod(facade_albedo, uv, 4.0).rgb, vec3(0.3, 0.59, 0.11));
					float glass_b = clamp(gloss + (1.0 - smoothstep(0.08, 0.3, lumb)) * 0.5, 0.0, 1.0);
					float room = step(0.59, hc) * (1.0 - smoothstep(0.04, 0.18, fl));
					vec3 tint = hc > 0.93 ? vec3(0.5, 0.66, 1.0) : (hc > 0.8 ? vec3(0.95, 0.94, 0.88) : vec3(1.0, 0.74, 0.45));
					float edge = smoothstep(0.02, 0.1, cf.x) * (1.0 - smoothstep(0.9, 0.98, cf.x)) * smoothstep(0.04, 0.14, cf.y) * (1.0 - smoothstep(0.86, 0.96, cf.y));
					emis += tint * room * edge * smoothstep(0.15, 0.45, glass_b) * night * (0.25 + 0.42 * hash(cid + 7.7)) * (0.23 + 0.77 * smoothstep(0.025,0.46,lum));
				} else {
					emis += fe * (0.03 + night * 0.9);
				}
			} else {
				col = vec3(0.16, 0.16, 0.17);
			}
		}
		// weathering: darker at street level, large damp and soot patches, and rain streaks running down from the
		// roof line. Without this a facade is one flat colour, which is what makes a city look like a toy.
		float wk = photo_wall ? 0.22 : 0.8;   // a photo has its own grime
		col *= 1.0 - wk * (0.22 - 0.22 * smoothstep(0.0, 7.0, m.y));
		float patches = noise(m * 0.09 + wpos.xz * 0.003) * 0.6 + noise(m * 0.31) * 0.4;
		col *= 1.0 + wk * (0.22 * patches - 0.16);
		float streak = noise(vec2(m.x * 1.7, m.y * 0.06 + floor(m.x * 1.7) * 3.1));
		col *= 1.0 - wk * 0.13 * smoothstep(0.55, 0.9, streak) * smoothstep(top - 9.0, top - 0.5, m.y + 4.0 * streak);
		rough = clamp(rough + (patches - 0.5) * 0.12, 0.0, 1.0);
		if (cust.a < 0.15) {
			// the window grid (whole bays, a 0.6 m margin at each corner) for distances where the 3D windows are gone
			float n = floor((face_w - 1.2) / bay + 0.5);
			float bx = m.x - 0.6;
			float bi = floor(bx / bay);
			float yy = m.y - ground_h;
			float k = floor(yy / floor_h);
			if (bi >= 0.0 && bi < n && yy > 0.0 && m.y < top - 0.35) {
				vec2 q = vec2(bx - bi * bay - bay * 0.5, yy - k * floor_h - sill);
				float frame_w = 0.09;
				if (abs(q.x) < win.x * 0.5 + frame_w && q.y > -frame_w && q.y < win.y + frame_w) {
					bool glass = abs(q.x) < win.x * 0.5 && q.y > 0.0 && q.y < win.y;
					if (glass) {
						float h = hash(vec2(bi, k) + floor(wpos.xz * 0.02));
						vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
						vec3 wv = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
						float fres = 0.2 + 0.8 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
						vec3 room = mix(vec3(0.07, 0.065, 0.06), vec3(0.2, 0.18, 0.15), h) * (1.0 - night * 0.8);
						// some rooms with the blinds down
						room = mix(room, vec3(0.3, 0.29, 0.26), step(0.82, h) * step(win.y * (0.3 + h * 0.5), q.y));
						emis = mix(room, sky_refl(reflect(-wv, wn)) * (0.75 - night * 0.55), fres);
						emis += vec3(1.0, 0.78, 0.5) * night * step(more_lit ? 0.42 : 0.55, h) * 0.9;
						col = vec3(0.02, 0.025, 0.03);
						rough = 0.05;
						metal = 0.2;
					} else {
						col = frame_col;
						rough = 0.5;
					}
				}
				// streaks under each window
				float under = q.y < 0.0 && q.y > -1.6 && abs(q.x) < win.x * 0.45 ? 1.0 : 0.0;
				col *= 1.0 - under * 0.06 * (1.0 + q.y / 1.6);
			}
		}
		if (cust.a > 0.65 && cust.a < 0.8) {
			metal = 0.62;
			rough = 0.32;
		}
		if (cust.a > 0.8) {
			col = cust.rgb;
			rough = 0.6;
			metal = 0.4;
		}
	}
	// Material in metres on blind walls, plinths and window reveals.
	if(is_roof<0.5 && cust.a<0.64 && dist<125.0){
		float lod=1.0-smoothstep(55.0,125.0,dist);
		float substrate=(photo_wall && m.y>ground_h)?0.18:1.0;
		vec2 local=m+vec2(bid*0.93,0.0);
		float dust=texture(wall_grain,local*vec2(0.44,0.065)).r;
		vec2 real_uv=local/1.5;
		vec3 aggregate=texture(stone,real_uv).rgb;
		// Real tangent-space normal detail on blind stone and concrete (metre scale).
		// A derivative basis keeps it correct on the procedural face regardless of mesh UV role.
		if(!photo_wall && metal<0.15 && rough>0.45){
			vec3 dp1=dFdx(VERTEX), dp2=dFdy(VERTEX);
			vec2 du1=dFdx(real_uv), du2=dFdy(real_uv);
			float orient=sign(du1.x*du2.y-du1.y*du2.x);
			vec3 t=normalize((dp1*du2.y-dp2*du1.y)*orient+vec3(0.000001));
			vec3 b=normalize((dp2*du1.x-dp1*du2.x)*orient+vec3(0.000001));
			vec3 n=texture(stone_normal,real_uv).xyz*2.0-1.0;
			NORMAL=normalize(mix(NORMAL,normalize(t*n.x+b*n.y+NORMAL*max(0.1,n.z)),lod*0.35));
			rough=mix(rough,texture(stone_rough,real_uv).r,lod*0.48);
		}
		float grain=texture(wall_grain,local*0.84).r;
		float course_h=m.y<ground_h?0.59:floor_h/4.0;
		vec2 size_m=vec2(1.22,course_h);
		vec2 cell=m/size_m;
		vec2 edge_m=abs(fract(cell+0.5)-0.5)*size_m;
		float px=max(0.002,max(fwidth(m.x),fwidth(m.y)));
		float seam=(1.0-smoothstep(0.002,0.009+px,min(edge_m.x,edge_m.y)))*min(1.0,0.012/px);
		float block=hash(floor(cell)+bid);
		float facing=kind<0.2 || m.y<ground_h?1.0:0.0;
		float panel=0.83+0.11*block+0.16*dust-0.42*seam*facing;
		float foot=1.0-smoothstep(0.0,0.83,m.y);
		// Rain runoff collects below ledges and in recessed joints.
		float runnel=texture(wall_grain,vec2(m.x*0.39,m.y*0.026)+bid*0.013).r;
		float below=mod(ground_h+sill-m.y+floor_h*12.0,floor_h);
		float stain=smoothstep(0.48,0.72,runnel)*(1.0-smoothstep(0.0,1.9,below));
		panel*=1.0-0.21*stain-0.095*foot*dust;
		float grit=0.76+0.32*grain+0.38*aggregate.r;
		col*=mix(1.0,panel*grit*(1.0-0.31*foot),lod*substrate);
		rough=clamp(rough+(grain-0.5)*0.28*substrate,0.11,0.98);
		if(!photo_wall && cust.a<0.3 && m.y<ground_h){
			vec3 r=reflect(normalize(wpos-CAMERA_POSITION_WORLD),normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz));
			vec2 env_uv=vec2(atan(r.x,-r.z)/6.283185+0.5,0.5-asin(clamp(r.y,-1.0,1.0))/3.14159);
			emis+=textureLod(panorama,env_uv,3.0).rgb*0.035*lod*(1.0-night);
		}
	}
	// Dust at pavement level and subtle mineral colour differences between blocks.
	if (cust.a < 0.3 && is_roof < 0.5) {
		float base = 1.0 - smoothstep(0.0, 1.35, m.y);
		float tint = fract(bid * 0.618034);
		col *= mix(vec3(0.96, 0.985, 1.02), vec3(1.035, 1.0, 0.94), tint);
		col *= mix(vec3(1.0), vec3(0.81, 0.78, 0.74), base);
		rough = mix(rough, 0.88, base * 0.5);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	// Local shop lighting fades above the lintel. Window rows use different
	// colour temperatures, tied to the facade rather than camera position.
	float tenancy=fract(sin(floor(m.y/3.1)*34.37+bid*7.57)*531.73);
	vec3 tint_lamp=mix(vec3(1.16,0.87,0.62),vec3(0.67,0.92,1.18),smoothstep(0.39,0.82,tenancy));
	float shop=1.0-smoothstep(2.75,4.1,m.y);
	EMISSION=emis*mix(vec3(1.0),tint_lamp*(1.02+0.22*shop),night);
	EMISSION+=col*night*shop*0.064*tint_lamp;
}
