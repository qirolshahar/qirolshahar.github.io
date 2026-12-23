shader_type spatial;
// Highway and ramp surface: asphalt with painted lines drawn from the strip's own coordinates
// (UV.x = metres across from the centre, UV.y = metres along).
render_mode cull_disabled;

uniform sampler2D asphalt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float width = 16.0;
uniform float lanes = 1.0;   // 1: a dashed line between the two lanes each way
uniform float wet = 0.0;     // rain: darker and glossy, so it mirrors the sky

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float band(float x, float c, float w) {
	float aa = fwidth(x) + 0.001;
	return smoothstep(c - w - aa, c - w, x) * (1.0 - smoothstep(c + w, c + w + aa, x));
}

void fragment() {
	vec3 col = texture(asphalt_tex, wpos.xz / 4.5).rgb * vec3(0.68, 0.705, 0.74);
	// Second scale breaks up the repeating asphalt and carries wear across paint.
	vec2 st = wpos.xz;
	float grain = dot(col, vec3(0.3, 0.59, 0.11));
	float patch = texture(asphalt_tex, vec2(st.x + st.y, st.y - st.x) / 22.7).g;
	float wear = smoothstep(0.015, 0.23, grain * 0.75 + patch * 0.25);
	col *= mix(0.91, 1.09, smoothstep(0.03, 0.26, patch));
	float u = UV.x;
	float v = UV.y;
	float au = abs(u);
	// Follow the centre of each lane through bends, including single-lane ramps.
	float lane_width=width*0.5/(1.0+lanes);
	float lateral=abs(mod(au,lane_width)-lane_width*0.5);
	float drift=0.065*sin(v*0.17)+0.042*sin(v*0.59);
	float tracks=(1.0-smoothstep(0.085,0.39,abs(lateral-0.79-drift)))
		*(1.0-smoothstep(0.16,0.71,fwidth(u)));
	col*=1.0-tracks*(0.08+0.075*wear);
	float yellow = band(au, 0.2, 0.08);
	float white = band(au, width * 0.5 - 0.55, 0.08);
	float edge = abs(fract(v / 12.0 + 0.3) - 0.5);
	float aa = clamp(fwidth(v) / 12.0, 0.001, 0.2);
	float dash = band(au, width * 0.25, 0.08) * (1.0 - smoothstep(0.2 - aa, 0.2 + aa, edge)) * lanes;
	float coverage = mix(0.68, 0.96, wear);
	white = max(white, dash) * coverage;
	yellow *= coverage;
	col = mix(col, vec3(0.95, 0.74, 0.14), yellow);
	col = mix(col, vec3(0.92, 0.92, 0.88), white);
	vec2 bump=texture(asphalt_n,st/4.5).rg*2.0-1.0;
	vec3 n=(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
	n+=vec3(bump.x,0.0,-bump.y)*mix(0.86,0.21,wet)*(1.0-0.5*max(yellow,white));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
	ALBEDO = col * mix(1.0, 0.6, wet * (1.0 - 0.5 * max(yellow, white)));
	ROUGHNESS = mix(mix(0.9-0.15*tracks, 0.6, max(yellow, white)), mix(0.17, 0.33, wear), wet);
}
