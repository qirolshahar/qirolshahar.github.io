shader_type spatial;
// Facade modules (windows, balconies, shopfronts). Vertex colour is the base colour; UV.x says what a part is:
// 0 solid, 0.25 metal, 0.5 glass (a room behind it by interior mapping, sky reflected on top), 0.75 shop photo,
// 0.9 awning (colour from INSTANCE_CUSTOM.yzw). INSTANCE_CUSTOM.x picks the shop photo / the room's look.
render_mode cull_back;

uniform sampler2D shop_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shop_e : source_color, filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
uniform sampler2D rooms : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 world_ray;
uniform float lit_cut = 0.38;   // v74: rooms with cust.y above this have a lamp on at night (was 0.5)

varying vec3 local_n;
varying vec3 opos;      // position in the module's frame
varying vec3 ocam;      // camera in the module's frame
varying vec4 cust;
varying float code;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	opos = VERTEX;
	local_n = NORMAL;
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
	return mix(sky_refl(local_ray), city, horizon * (0.84 - 0.28 * night));
}

void fragment() {
	vec3 col = COLOR.rgb;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float rough = 0.8;
	float metal = 0.0;
	vec3 emis = vec3(0.0);
	float spec = 0.5;
	vec3 strip=mix(vec3(1.0,0.53,0.24),vec3(0.24,0.79,1.0),step(0.48,fract(cust.x*5.73)));
	if(code>0.95){
		col=strip*0.58;
		emis=strip*(0.09+night*1.02);
		spec=0.22;
		rough=0.23;
	} else if (code > 0.85) {
		col = cust.yzw;
		// canvas stripes
		float shop_id = floor(cust.x * 14.0 + 0.5);
		float cloth_style = mod(shop_id, 3.0);
		// A coherent building palette is still visible, with the shop's own
		// subdued brand colour on the cover rather than one colour across a block.
		vec3 retail = vec3(0.16,0.19,0.21);
		if(shop_id==0.0||shop_id==3.0||shop_id==5.0||shop_id==8.0) retail=vec3(0.30,0.090,0.034);
		else if(shop_id==10.0||shop_id==11.0) retail=vec3(0.035,0.19,0.10);
		else if(shop_id==2.0||shop_id==7.0) retail=vec3(0.040,0.13,0.23);
		else if(shop_id==4.0||shop_id==9.0||shop_id==12.0) retail=vec3(0.21,0.065,0.13);
		col=mix(col,retail,0.49);
		float rigid=1.0-step(0.895,code);
		// Keep a coordinated street colour, but vary the cloth finish per shop.
		col = mix(col, mix(vec3(0.22,0.23,0.21),vec3(0.42,0.29,0.17),step(0.5,cloth_style)),0.13*cloth_style);
		col *= mix(1.0, 0.85 + 0.15 * step(0.5, fract(opos.x * (1.6 + 0.45*cloth_style))), step(0.5,cloth_style));
		// Flat contemporary powder-coated awnings share the same mesh/material
		// batch; canvas remains matte and striped, metal has a soft sheen.
		rough = mix(0.9,0.48,rigid);
		metal = 0.22*rigid;
		col=mix(col,mix(col,vec3(0.12,0.14,0.16),0.40),rigid);
		// The mesh has actual underside vertex shading, previously discarded
		// by the canopy tint. Fine weave fades out before pixel aliasing.
		float weave=cos(opos.x*250.0)*cos((opos.y+opos.z)*250.0);
		float resolved_weave=1.0-smoothstep(0.003,0.018,max(fwidth(opos.x),fwidth(opos.y+opos.z)));
		col *= mix(0.70,1.0,COLOR.r)*(1.0+0.035*weave*resolved_weave*(1.0-rigid));
	} else if (code > 0.6) {
		// shop photo: a 36 m strip of 14 shops, each module shows one of them
		// v61: the photo sits 0.45 m behind the glass (parallax), the glass itself mirrors a little sky
		vec3 dir = normalize(opos - ocam);
		vec3 q = opos + dir * (0.35 / max(-dir.z, 0.35));
		float rx = q.x / max(UV2.x, 0.1) + 0.5;
		float sx = clamp(rx, 0.015, 0.985);
		// Use the shop interior beneath the original baked signage. New exterior labels are actual mesh letters.
		vec2 uv = vec2(cust.x + sx / 14.0, mix(1.0,0.44,clamp((q.y-0.1)/max(UV2.y,0.1),0.0,1.0)));
		// past the photo's edge the view meets the shop's dark side wall, not a smeared copy of its last column
		float inside = 1.0 - smoothstep(0.0, 0.03, max(-rx, rx - 1.0));
		vec3 shop = texture(shop_c, uv).rgb * mix(0.18, 1.0, inside);
		float door = step(0.78,code);
		float fres = 0.08 + door*0.10 + 0.4 * pow(1.0 - clamp(-dir.z, 0.0, 1.0), 3.0);
		// Interior photography represents light transmitted through a dark glass
		// surface, not sunlit wall paint. Previously the sun and the emission
		// both lit the photo; white merchandise clipped into glaring sheets.
		vec3 reflection=pane(reflect(dir,vec3(0.0,0.0,1.0)),wn);
		vec3 shop_light=texture(shop_e,uv).rgb;
		float peak=max(max(shop_light.r,shop_light.g),shop_light.b);
		vec3 transmission=shop*(0.91-0.53*night)+shop_light*(0.08+night*0.90)/(1.0+0.55*peak);
		transmission*=inside*(1.0-door*0.18);
		col=vec3(0.017,0.022,0.026);
		metal=0.025;
		spec=0.18;
		rough=mix(0.15,0.12,door);
		emis=transmission*(1.0-fres)+reflection*fres*(0.46-0.32*night);
	} else if (code > 0.4) {
		// interior mapping: trace the view ray into a box room behind the glass
		vec3 dir = normalize(opos - ocam);
		vec3 ro = opos;
		float room_w = 3.4, room_d = 3.1, floor_y = 0.0, ceil_y = 3.12;
		dir.x = abs(dir.x) < 0.0001 ? 0.0001 : dir.x;
		dir.y = abs(dir.y) < 0.0001 ? 0.0001 : dir.y;
		dir.z = min(-0.001,dir.z);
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
		// Sample the furnished portion of one of twelve bays, removing its
		// exterior frame. Project onto the box, so the back and side walls
		// move with the viewer instead of sticking to the pane.
		vec2 coord = vec2(hit.x / room_w + 0.5, 1.0 - hit.y / ceil_y);
		if (t == tx) coord.x = -hit.z / room_d;
		if (t == ty) coord.y = -hit.z / room_d;
		vec2 unit = floor(vec2(cust.x, pick) * vec2(3.999, 2.999));
		vec2 interior_uv = (unit + mix(vec2(0.11,0.24),vec2(0.88,0.91),clamp(coord,0.0,1.0))) / vec2(4.0,3.0);
		vec3 furnished = texture(rooms, interior_uv).rgb;
		float lightness = dot(furnished,vec3(0.24,0.64,0.12));
		room *= mix(0.23, 1.38, smoothstep(0.035,0.65,lightness));
		room += furnished * vec3(0.44,0.32,0.29);
		// darker deeper in, a lamp in some rooms at night
		room *= mix(1.0, 0.45, clamp(-hit.z / room_d, 0.0, 1.0));
		float lit = step(lit_cut, cust.y);
		// blinds pulled down part of the way in some windows
		float blind = step(0.7, pick) * step(opos.y, 2.6) * step(2.6 - (0.4 + pick * 1.2), opos.y);
		float slats = 0.9 + 0.1 * sin(opos.y * 64.0) * (1.0-smoothstep(0.02,0.09,fwidth(opos.y)));
		room = mix(room, vec3(0.47,0.43,0.36) * slats, blind * 0.82);
		// An inset curtain plane slides against the room as the viewer walks by.
		vec3 fabric_hit=ro+dir*((-0.24-ro.z)/dir.z);
		float fold_x=fabric_hit.x+0.023*sin(2.4*fabric_hit.y+pick*8.0);
		float pleats=cos(fold_x*41.0+pick*17.0);
		float resolved=1.0-smoothstep(0.025,0.09,fwidth(fold_x));
		float opening=0.18+0.82*fract(pick*5.32);
		float curtain=smoothstep(opening,opening+0.045,abs(fold_x));
		curtain*=step(0.18,pick)*step(pick,0.69)*step(0.22,fabric_hit.y);
		curtain*=1.0-smoothstep(32.0,65.0,length(world_ray));
		vec3 cloth=mix(vec3(0.43,0.36,0.29),vec3(0.56,0.59,0.6),pick);
		room=mix(room,cloth*(0.78+0.22*pleats*resolved),curtain*0.84);
		// Corner shading follows the ray hit, not the window frame.
		vec3 gaps=max(vec3(room_w*0.5-abs(hit.x),min(hit.y,ceil_y-hit.y),room_d+hit.z),vec3(0.0));
		float corner=min(max(gaps.x,gaps.y),min(max(gaps.y,gaps.z),max(gaps.x,gaps.z)));
		room*=mix(0.64,1.0,smoothstep(0.0,0.39,corner));
		// glass: reflection by Fresnel over the room
		vec3 n = vec3(0.0, 0.0, 1.0);
		float fres = 0.145 + 0.80 * pow(1.0 - clamp(abs(dot(-dir, n)),0.0,1.0), 4.0);
		vec3 refl = pane(reflect(dir, n), wn);
		// what the eye gets through glass is not lit by the sun on the facade: the room's own light and the
		// mirrored sky both go out as emission, the surface itself is a dark specular sheet
		float day = 1.0 - night;
		vec3 room_light = room * (0.2 * day + night * lit * 0.77 + night * 0.03);
		// Lamps vary by apartment; unlit rooms keep the cool exterior fill.
		float lamp = hash(vec2(cust.x, cust.y) * 31.0);
		vec3 bulb = mix(vec3(1.17, 0.91, 0.67), vec3(0.82, 0.94, 1.13), smoothstep(0.48, 0.92, lamp));
		room_light *= mix(vec3(1.0), bulb * (0.54 + 0.62 * lamp), lit * night);
		// window frame reflections: the facade opposite darkens the lower part of the mirror
		vec3 rd = reflect(dir, n);
		vec3 mirror = refl * mix(0.55, 0.9, smoothstep(-0.05, 0.25, rd.y)) * (0.25 + 0.75 * day);
		emis = mix(room_light, mirror, fres);
		col = vec3(0.02, 0.025, 0.03);
		rough = 0.04;
		metal = 0.2;
	} else if (code > 0.34 && code < 0.4) {
		// Solid sign housing: distinct real powder-coated finishes for retail types.
		float category=floor(cust.x*14.0+0.5);
		col=vec3(0.022,0.026,0.030);
		if(category==0.0||category==3.0||category==5.0||category==8.0) col=vec3(0.065,0.038,0.022);
		else if(category==10.0) col=vec3(0.020,0.060,0.042);
		else if(category==4.0||category==9.0||category==11.0||category==12.0) col=vec3(0.047,0.026,0.034);
		rough=0.53;metal=0.23;
	} else if (code > 0.2) {
		rough = 0.35;
		metal = 0.7;
	} else if (code < 0.015 && UV2.x > 0.1) {
		// Actual storefront plinths, not flat painted boxes. Use the existing
		// stone photo on each face at physical scale; UV2 is only populated
		// by the shop mesh. The door opening and collision are untouched.
		vec3 n=abs(local_n);
		vec2 st_uv=n.z>n.x&&n.z>n.y?opos.xy:(n.x>n.y?opos.zy:opos.xz);
		st_uv*=0.85;
		vec3 stone_c=texture(stone,st_uv).rgb;
		float sl=dot(stone_c,vec3(0.2126,0.7152,0.0722));
		col=mix(col,vec3(sl)*vec3(0.19,0.18,0.17),0.68);
		rough=mix(0.66,0.94,texture(stone_rough,st_uv).r);
		spec=0.23;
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
	SPECULAR=spec;
	EMISSION = emis;
}
