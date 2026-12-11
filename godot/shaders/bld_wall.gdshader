shader_type spatial;
// Building walls. The mesh is a unit box (x,z -0.5..0.5, y 0..1) scaled per instance; INSTANCE_CUSTOM rgb is the
// colour and a the role: 0.1 the main mass (paints its window grid, which the 3D windows cover up close),
// 0.5 trim (bands, plinth, cornice, pilasters), 0.9 roof plant.
// kind: 0 render/plaster, 0.33 brick, 0.66 glass-and-panel office.
render_mode cull_back;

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

varying vec2 m;       // metres along the face from its corner, metres up
varying float face_w;
varying float top;
varying float is_roof;
varying vec4 cust;
varying vec3 wpos;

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
}


#include "res://shaders/sky_refl.gdshaderinc"

void fragment() {
	vec3 col = cust.rgb;
	float rough = 0.88;
	float metal = 0.0;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 emis = vec3(0.0);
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
		// Photographic facade PBR: the source pack provides matched colour, normal and emissive maps.
		// Tile at architectural scale; keep the procedural window grid for distant LODs.
		if (use_facade_texture && cust.a < 0.8) {
			vec2 facade_uv = m / vec2(7.0, 7.0);
			vec4 photo = texture(facade_albedo, facade_uv);
			col = mix(col, photo.rgb * cust.rgb * 1.35, 0.72);
			NORMAL_MAP = texture(facade_normal, facade_uv).rgb;
			NORMAL_MAP_DEPTH = 0.42;
			emis += texture(facade_emission, facade_uv).rgb * (0.35 + night * 0.65);
			rough = mix(rough, 0.72, 0.55);
		}
		// weathering: darker at street level, large damp and soot patches, and rain streaks running down from the
		// roof line. Without this a facade is one flat colour, which is what makes a city look like a toy.
		col *= 0.78 + 0.22 * smoothstep(0.0, 7.0, m.y);
		float patches = noise(m * 0.09 + wpos.xz * 0.003) * 0.6 + noise(m * 0.31) * 0.4;
		col *= 0.84 + 0.22 * patches;
		float streak = noise(vec2(m.x * 1.7, m.y * 0.06 + floor(m.x * 1.7) * 3.1));
		col *= 1.0 - 0.13 * smoothstep(0.55, 0.9, streak) * smoothstep(top - 9.0, top - 0.5, m.y + 4.0 * streak);
		rough = clamp(rough + (patches - 0.5) * 0.12, 0.0, 1.0);
		if (cust.a < 0.3) {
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
						emis += vec3(1.0, 0.78, 0.5) * night * step(0.55, h) * 0.9;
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
		if (cust.a > 0.8) {
			col = cust.rgb;
			rough = 0.6;
			metal = 0.4;
		}
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emis;
}
