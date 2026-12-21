shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec2 extent;
uniform vec2 hub[4];
varying vec2 local_m;
void vertex(){
	local_m=VERTEX.xz;
}
void fragment(){
	vec2 q=abs(local_m)-extent+vec2(0.30,0.48);
	float d=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0);
	float chassis=1.0-smoothstep(-0.28,0.66,d);
	float tyre=0.0;
	for(int i=0;i<4;i++){
		vec2 delta=(local_m-hub[i])/vec2(0.22,0.38);
		tyre=max(tyre,1.0-smoothstep(0.24,1.24,length(delta)));
	}
	float fade=1.0-smoothstep(19.0,34.0,length(VERTEX));
	ALBEDO=vec3(0.006,0.009,0.014);
	ALPHA=fade*(1.0-(1.0-0.69*chassis)*(1.0-0.81*tyre));
}
