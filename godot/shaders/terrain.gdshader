shader_type spatial;
// The land around the city: sunlit grass with dry patches, bare earth and rock on steep banks, rock and snow up on the
// mountains, all from the height and the slope so one material covers the whole terrain.
render_mode cull_disabled;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_a : source_color = vec3(0.25, 0.43, 0.13);
uniform vec3 grass_b : source_color = vec3(0.47, 0.55, 0.22);
uniform vec3 dry : source_color = vec3(0.74, 0.66, 0.42);
uniform vec3 earth : source_color = vec3(0.55, 0.45, 0.33);
uniform vec3 rock : source_color = vec3(0.56, 0.53, 0.5);
uniform vec3 snow : source_color = vec3(0.95, 0.96, 0.98);
uniform float damp = 0.0;
uniform float night = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 tex = texture(grass_tex, wpos.xz / 5.0).rgb;
	vec3 tex2 = texture(grass_tex, wpos.xz / 37.0).rgb;
	float detail = mix(dot(tex, vec3(0.33)) * 1.6, dot(tex2, vec3(0.33)) * 1.6, smoothstep(40.0, 200.0, dist));
	float n = fbm(wpos.xz / 60.0);
	float n2 = fbm(wpos.xz / 9.0 + 7.3);
	vec3 col = mix(grass_a, grass_b, smoothstep(0.3, 0.75, n));
	col = mix(col, dry, smoothstep(0.55, 0.85, fbm(wpos.xz / 180.0 + 3.1)) * 0.7);
	col *= 0.62 + 0.6 * detail;
	// small clumps and darker tufts so it doesn't read as a lawn
	col *= 0.85 + 0.3 * noise(wpos.xz * 1.7);
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	// bare earth on banks and steep slopes, grey rock higher up the mountains
	col = mix(col, earth * (0.85 + 0.3 * n2), smoothstep(0.28, 0.45, slope + n2 * 0.1));
	float high = smoothstep(90.0, 170.0, wpos.y + n * 30.0);
	vec2 strata=vec2(wpos.x+wpos.z*0.46,wpos.y*4.2+0.47*wpos.x+0.28*wpos.z);
	float beds=noise(strata*0.31+3.1*n2);
	col = mix(col, rock * (0.56 + 0.46 * n2 + 0.39*beds), max(high, smoothstep(0.42, 0.7, slope)));
	col = mix(col, snow, smoothstep(210.0, 250.0, wpos.y + n * 40.0 + 32.0*(beds-0.5)) * (1.0 - smoothstep(0.45, 0.75, slope)));
	// wet dark band just above the canal
	col *= mix(0.7, 1.0, smoothstep(-1.4, 0.3, wpos.y));
	// moonlit fields: darker and a little bluer, so open country doesn't outshine the lit streets
	col = mix(col, col * vec3(0.66, 0.72, 0.9), night);
	float soak = damp * (1.0 - smoothstep(125.0, 210.0, wpos.y)) * (0.65 + 0.35 * n2);
	// Surface gradient in view space. Use the photographed grass close up,
	// then follow the exposed bedding on rock faces. Fade before aliasing.
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 sx=cross(dy,NORMAL), sy=cross(NORMAL,dx);
	float det=dot(dx,sx);
	float height_m=mix(0.023*detail,0.105*beds,max(high,smoothstep(0.25,0.57,slope)));
	vec3 gradient=dFdx(height_m)*sx+dFdy(height_m)*sy;
	gradient*=sign(det)/max(abs(det),0.0000001);
	float fade=1.0-smoothstep(22.0,96.0,dist);
	NORMAL=normalize(NORMAL-gradient*fade/(1.0+2.0*length(gradient)));
	ALBEDO = col * (1.0 - 0.27 * soak);
	ROUGHNESS = mix(0.95, 0.51, soak);
	SPECULAR = 0.2 + 0.16 * soak;
}
