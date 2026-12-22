shader_type spatial;
// The clear lacquer on car paint: drawn over the body as a second, added layer. Outdoors it mirrors the city's
// streets (a panorama taken in the game, tools/make_city_pano.py) faintly, mostly at grazing angles like real
// lacquer, dimmed with the daylight. Indoors (garage, showroom, any room) no city shows in it, only a soft room
// glow. Up close the player shows in it as a faint, blurred figure (v70: much less shine than v66).
render_mode blend_add, depth_draw_never, unshaded, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D city_refl : source_color, filter_linear_mipmap, repeat_enable;
uniform float light_k = 1.0;     // daylight: 1 by day, low at night (set by DayNight)
uniform vec3 lamp_position[4];
uniform vec3 lamp_colour[4];
uniform bool multi_layer = false;
uniform bool window_glass = false;
uniform float strength = 1.0;
uniform float wetness = 0.0;
uniform float overcast = 0.0;
varying vec3 surface_pos;

void vertex() {
	surface_pos = VERTEX;
}
uniform float outdoor = 1.0;     // 1 when the player is outside, 0 indoors (no city mirrored in a room)
uniform vec3 viewer = vec3(0.0, -1000.0, 0.0);   // the player's feet (far away while driving)

// how much a ray from p along r is blocked by a capsule a..b of radius rad (soft edge), 0 when it passes by
float capsule_hit(vec3 p, vec3 r, vec3 a, vec3 b, float rad) {
	vec3 d2 = b - a;
	vec3 w = p - a;
	float bb = dot(r, d2);
	float c = dot(d2, d2);
	float d = dot(r, w);
	float e = dot(d2, w);
	float den = max(c - bb * bb, 1e-5);
	float s = clamp((e - bb * d) / den, 0.0, 1.0);
	vec3 q = a + s * d2;
	float t = max(dot(q - p, r), 0.0);
	float dist = length(p + t * r - q);
	// blurred like a reflection in curved paint, and only near the car
	return (1.0 - smoothstep(rad * 0.6, rad * 1.6, dist)) * (1.0 - smoothstep(2.0, 4.5, t)) * step(0.05, t);
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Beads stay on the panel as it moves. Fade before they become subpixel.
	float film = wetness * outdoor;
	float near_mask = 1.0 - smoothstep(1.8, 5.5, length(VERTEX));
	float bead = 0.0;
	if (film * near_mask > 0.01) {
		vec2 grid = vec2(surface_pos.x + 0.61 * surface_pos.y, surface_pos.z + 0.79 * surface_pos.y) * 64.0;
		vec2 cell = floor(grid);
		float pick = fract(sin(dot(cell, vec2(37.1, 93.7))) * 1832.18);
		vec2 q = fract(grid) - 0.25 - vec2(pick, fract(pick * 17.0)) * 0.5;
		bead = (1.0 - smoothstep(0.05, 0.23, length(q))) * smoothstep(0.56, 0.95, pick) * film * near_mask;
		n = normalize(n + vec3(q.x, 0.0, q.y) * bead * 2.2);
	}
	vec3 r = reflect(-v, n);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
	vec2 uv = vec2(atan(r.x, -r.z) / 6.2831853 + 0.5, 0.5 - asin(clamp(r.y, -1.0, 1.0)) / 3.1415927);
	// Broader paint reflections at normal incidence, crisp at grazing angles.
	float blur=window_glass?0.68:mix(0.48,1.23,ndv);
	blur+=smoothstep(12.0,52.0,length(VERTEX))*1.15;
	vec3 city = textureLod(city_refl, uv, max(0.45,blur-0.44*film)).rgb;
	if(window_glass){
		city*=mix(vec3(0.80,0.94,0.93),vec3(1.0),fres);
		fres+=0.052*(1.0-fres);
	}
	// below the horizon the lacquer shows plain dark street, not the painted lines under the camera
	city = mix(city, vec3(0.05), 1.0 - smoothstep(-0.5, -0.05, r.y));
	// Keep shadow detail in the clear coat and compress bright sky reflections.
	city = city * (0.16 + 1.24 * city) / (1.0 + 0.22 * city);
	// indoors: a plain soft room, a little light from the ceiling, dark floor
	vec3 room = mix(vec3(0.02), vec3(0.16), smoothstep(-0.2, 0.6, r.y));
	float luma = dot(city, vec3(0.2126, 0.7152, 0.0722));
	city = mix(city, vec3(luma) * vec3(0.93, 0.98, 1.06), overcast * 0.72);
	// A sharper secondary reflection of the skyline on curved side panels.
	float shoulder=1.0-smoothstep(0.03,0.53,abs(r.y));
	if(!window_glass){
		fres+=0.21*shoulder*(1.0-fres)*(1.0-0.65*overcast);
	}
	// Upward-facing panels reflect the sky even away from the horizon.
	if(!window_glass){
		fres+=0.082*smoothstep(0.10,0.65,r.y)*(1.0-fres);
	}
	// The outer varnish has a narrow specular lobe over a softer metal base.
	float occlusion=1.0;
	if(multi_layer){
		occlusion=clamp(COLOR.r,0.12,1.0);
		// Integrate the reflection over the pixel footprint on curved panels.
		float spread=max(length(dFdx(r)),length(dFdy(r)));
		float lod=clamp(log2(max(spread*315.0,1.0)),.72,4.8);
		vec3 env=textureLod(city_refl,uv,lod).rgb;
		float sky=smoothstep(-.12,.28,r.y);
		float facing=pow(1.0-ndv,4.6);
		float reflection=dot(env,vec3(.2126,.7152,.0722));
		float peak=smoothstep(.59,.98,reflection);
		vec3 varnish=env*env*(.54+.77*peak);
		varnish=mix(varnish,vec3(.035,.04,.048),1.0-smoothstep(-.46,-.10,r.y));
		city=mix(varnish,city,.18+.56*overcast);
		fres=clamp(.069+.73*facing+.24*shoulder+.074*sky+.065*peak,.04,.83);
	}
	vec3 c = mix(room, city, outdoor) * (fres * (1.0 + 0.22 * film) + 0.14 * bead);
	// the player: legs, body, head; hides what is behind them and shows their own dim colours
	vec3 f = viewer;
	float legs = capsule_hit(wp, r, f + vec3(0.0, 0.15, 0.0), f + vec3(0.0, 0.85, 0.0), 0.16);
	float body = capsule_hit(wp, r, f + vec3(0.0, 0.95, 0.0), f + vec3(0.0, 1.42, 0.0), 0.22);
	float head = capsule_hit(wp, r, f + vec3(0.0, 1.60, 0.0), f + vec3(0.0, 1.66, 0.0), 0.12);
	float hit = max(legs, max(body, head));
	vec3 me = vec3(0.12, 0.16, 0.28) * legs;
	me = mix(me, vec3(0.24), body);
	me = mix(me, vec3(0.55, 0.40, 0.30), head);
	c = c * (1.0 - hit * 0.9) + me * 0.5;
	// A second sharper reflection for the wet clear coat, faded below the sill.
	vec3 spec=textureLod(city_refl,uv,0.65).rgb;
	c+=spec*spec*film*(0.04+0.18*fres)*smoothstep(-0.18,0.15,r.y)*outdoor;
	// Mirror only nearby street lamps. A broad lobe sits under the clear coat.
	vec3 highlights=vec3(0.0);
	if(outdoor>0.0 && light_k<0.85 && length(VERTEX)<28.0){
		for(int i=0;i<4;i++){
			vec3 to_light=lamp_position[i]-wp;
			float d2=max(dot(to_light,to_light),0.001);
			float lobe=max(0.0,dot(r,to_light*inversesqrt(d2)));
			highlights+=lamp_colour[i]*(0.094*pow(lobe,16.0)+0.58*pow(lobe,128.0))*100.0/(62.0+d2);
		}
	}
	// Keep flake glints tied to the panel and fade them out at pixel scale.
	if(multi_layer && near_mask>0.0){
		vec3 q=fract(floor(surface_pos*350.0)*vec3(0.1031,0.1030,0.0973));
		q+=dot(q,q.yzx+33.33);
		float grain=fract((q.x+q.y)*q.z);
		float resolve=1.0-smoothstep(0.0013,0.005,length(fwidth(surface_pos)));
		c+=vec3(1.0,0.84,0.62)*pow(grain,16.0)*0.078*near_mask*resolve*max(n.y,0.0);
	}
	ALBEDO = (c*light_k+highlights*outdoor)*strength*occlusion;
}
