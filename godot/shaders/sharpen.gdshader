// Contrast-adaptive sharpening: brings back the crisp edges and texture detail that anti-aliasing and
// texture filtering soften, without halos. One cheap full-screen pass (5 reads per pixel).
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount : hint_range(0.0, 1.0) = 0.6;

uniform float dusk;
uniform float rain;
uniform float moving;
uniform bool soft_lights;
vec3 bright(vec2 uv){
	vec3 x=texture(screen_tex,clamp(uv,vec2(0.0),vec2(1.0))).rgb;
	return x*smoothstep(0.48,0.96,max(x.r,max(x.g,x.b)));
}
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec3 n = texture(screen_tex, SCREEN_UV + vec2(0.0, -px.y)).rgb;
	vec3 s = texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb;
	vec3 e = texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb;
	vec3 w = texture(screen_tex, SCREEN_UV + vec2(-px.x, 0.0)).rgb;
	vec3 mn = min(c, min(min(n, s), min(e, w)));
	vec3 mx = max(c, max(max(n, s), max(e, w)));
	vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(1e-4)), 0.0, 1.0));
	vec3 wgt = -amp * mix(0.045, 0.17, amount);
	vec3 res = (c + (n + s + e + w) * wgt) / (1.0 + 4.0 * wgt);
	// Preserve neutral reference white. The HUD draws after this pass.
	vec2 delta=SCREEN_UV-vec2(0.5,0.47);
	float y=dot(c,vec3(0.2126,0.7152,0.0722));
	float shade=1.0-smoothstep(0.05,0.63,y);
	res=mix(vec3(y),res,1.025+0.06*dusk);
	res+=vec3(-0.008,0.009,0.024)*shade*(0.36+0.64*dusk);
	res+=vec3(0.018,0.006,-0.009)*smoothstep(0.35,0.82,y);
	if(soft_lights && dusk>0.01){
		vec3 bloom=vec3(0.0);
		for(int j=0;j<6;j++){
			float a=float(j)*1.04719755;
			vec2 v=vec2(cos(a),sin(a));
			bloom+=bright(SCREEN_UV+v*px*vec2(3.4,2.1));
			bloom+=bright(SCREEN_UV+v*px*vec2(8.8,6.6))*0.55;
		}
		res+=bloom*(0.014+rain*0.009)*dusk;
	}
	if(moving>0.01){
		vec2 offset=delta*dot(delta,delta)*moving*0.043;
		res=mix(res,0.5*(texture(screen_tex,SCREEN_UV-offset).rgb+texture(screen_tex,SCREEN_UV-offset*0.46).rgb),moving*smoothstep(0.08,0.41,dot(delta,delta))*0.42);
	}
	res*=1.0-0.22*dot(delta,delta);
	COLOR = vec4(clamp(res, 0.0, 1.0), 1.0);
}
