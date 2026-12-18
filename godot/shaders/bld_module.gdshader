shader_type spatial;
// Facade modules (windows, balconies, shopfronts). Vertex colour is the base colour; UV.x says what a part is:
// 0 solid, 0.25 metal, 0.5 glass (a room behind it by interior mapping, sky reflected on top), 0.75 shop photo,
// 0.9 awning (colour from INSTANCE_CUSTOM.yzw). INSTANCE_CUSTOM.x picks the shop photo / the room's look.
render_mode cull_back;

uniform sampler2D shop_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shop_e : source_color, filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 world_ray;
uniform float lit_cut = 0.38;   // v74: rooms with cust.y above this have a lamp on at night (was 0.5)

varying vec3 opos;      // position in the module's frame
varying vec3 ocam;      // camera in the module's frame
varying vec4 cust;
varying float code;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	opos = VERTEX;
	world_ray = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	ocam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	cust = INSTANCE_CUSTOM;
	code = UV.x;
}

#include "res://shaders/sky_refl.gdshaderinc"
// Rotate the panorama with the world, not with each window module.
vec3 pane(vec3 local_ray, vec3 normal_world) {
	vec3 r = reflect(normalize(world_ray), normal_world);
	vec2 uv = vec2(atan(r.x, -r.z) / 6.2831853 + 0.5, 0.5 - asin(clamp(r.y, -1.0, 1.0)) / 3.1415927);
	vec3 city = textureLod(panorama, uv, 2.1).rgb;
	float horizon = 1.0 - smoothstep(0.18, 0.65, abs(r.y));
	return mix(sky_refl(local_ray), city, horizon * (0.68 - 0.34 * night));
}

void fragment() {
	vec3 col = COLOR.rgb;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float rough = 0.8;
	float metal = 0.0;
	vec3 emis = vec3(0.0);
	if (code > 0.85) {
		col = cust.yzw;
		// canvas stripes
		col *= 0.88 + 0.12 * step(0.5, fract(opos.x * 2.2));
		rough = 0.9;
	} else if (code > 0.6) {
		// shop photo: a 36 m strip of 14 shops, each module shows one of them
		// v61: the photo sits 0.45 m behind the glass (parallax), the glass itself mirrors a little sky
		vec3 dir = normalize(opos - ocam);
		vec3 q = opos + dir * (0.35 / max(-dir.z, 0.35));
		float rx = q.x / 3.4 + 0.5;
		float sx = clamp(rx, 0.015, 0.985);
		vec2 uv = vec2(cust.x + sx / 14.0, 1.0 - clamp((q.y - 0.1) / 3.3, 0.0, 1.0));
		// past the photo's edge the view meets the shop's dark side wall, not a smeared copy of its last column
		float inside = 1.0 - smoothstep(0.0, 0.03, max(-rx, rx - 1.0));
		vec3 shop = texture(shop_c, uv).rgb * mix(0.18, 1.0, inside);
		float fres = 0.08 + 0.4 * pow(1.0 - clamp(-dir.z, 0.0, 1.0), 3.0);
		col = mix(shop, pane(reflect(dir, vec3(0.0, 0.0, 1.0)), wn), fres * (1.0 - night * 0.7));
		rough = 0.12;
		emis = texture(shop_e, uv).rgb * (0.2 + night * 1.8) * (1.0 - fres) * inside;
	} else if (code > 0.4) {
		// interior mapping: trace the view ray into a box room behind the glass
		vec3 dir = normalize(opos - ocam);
		vec3 ro = opos;
		float room_w = 3.4, room_d = 4.0, floor_y = 0.0, ceil_y = 2.9;
		float tx = (dir.x > 0.0 ? (room_w * 0.5 - ro.x) : (-room_w * 0.5 - ro.x)) / dir.x;
		float ty = (dir.y > 0.0 ? (ceil_y - ro.y) : (floor_y - ro.y)) / dir.y;
		float tz = (-room_d - ro.z) / dir.z;
		float t = min(min(tx, ty), tz);
		vec3 hit = ro + dir * t;
		float pick = hash(vec2(cust.x * 91.0, cust.y * 57.0));
		vec3 wall = mix(vec3(0.75, 0.72, 0.66), vec3(0.62, 0.66, 0.7), pick);
		vec3 room;
		if (t == tz) {
			room = wall * 0.8;
			// a picture or a shelf on the back wall
			if (abs(hit.x - (pick - 0.5)) < 0.45 && hit.y > 1.2 && hit.y < 1.9) room = mix(vec3(0.25, 0.3, 0.35), vec3(0.6, 0.4, 0.25), pick);
		} else if (t == tx) {
			room = wall * 0.62;
		} else if (dir.y < 0.0) {
			room = mix(vec3(0.36, 0.25, 0.16), vec3(0.5, 0.48, 0.45), step(0.5, pick)) * 0.8;
		} else {
			room = vec3(0.85);
		}
		// darker deeper in, a lamp in some rooms at night
		room *= mix(1.0, 0.45, clamp(-hit.z / room_d, 0.0, 1.0));
		float lit = step(lit_cut, cust.y);
		// blinds pulled down part of the way in some windows
		float blind = step(0.7, pick) * step(opos.y, 2.6) * step(2.6 - (0.4 + pick * 1.2), opos.y);
		room = mix(room, vec3(0.82, 0.8, 0.74), blind);
		// glass: reflection by Fresnel over the room
		vec3 n = vec3(0.0, 0.0, 1.0);
		float fres = 0.12 + 0.88 * pow(1.0 - abs(dot(-dir, n)), 4.0);
		vec3 refl = pane(reflect(dir, n), wn);
		// what the eye gets through glass is not lit by the sun on the facade: the room's own light and the
		// mirrored sky both go out as emission, the surface itself is a dark specular sheet
		float day = 1.0 - night;
		vec3 room_light = room * (0.2 * day + night * lit * 0.95 + night * 0.03);
		// Lamps vary by apartment; unlit rooms keep the cool exterior fill.
		float lamp = hash(vec2(cust.x, cust.y) * 31.0);
		vec3 bulb = mix(vec3(1.17, 0.91, 0.67), vec3(0.82, 0.94, 1.13), smoothstep(0.48, 0.92, lamp));
		room_light *= mix(vec3(1.0), bulb * (0.82 + 0.33 * lamp), lit * night);
		// window frame reflections: the facade opposite darkens the lower part of the mirror
		vec3 rd = reflect(dir, n);
		vec3 mirror = refl * mix(0.55, 0.9, smoothstep(-0.05, 0.25, rd.y)) * (0.25 + 0.75 * day);
		emis = mix(room_light, mirror, fres);
		col = vec3(0.02, 0.025, 0.03);
		rough = 0.04;
		metal = 0.2;
	} else if (code > 0.2) {
		rough = 0.35;
		metal = 0.7;
	} else if (code > 0.02 && code < 0.1) {
		// wrought iron balusters: drawn, not modelled
		if (fract(opos.x / 0.13) > 0.22 && opos.y > 0.16 && opos.y < 0.96) discard;
		rough = 0.5;
		metal = 0.6;
	} else if (code > 0.1) {
		// balcony glass: a pale green-blue sheet that mirrors the sky
		vec3 dir = normalize(opos - ocam);
		col = mix(vec3(0.42, 0.52, 0.55), pane(reflect(dir, vec3(0.0, 0.0, 1.0)), wn), 0.45);
		rough = 0.08;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emis;
}
