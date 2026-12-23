shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
varying vec3 lp;
void vertex(){lp=VERTEX;}
void fragment(){
 float r=length(lp.xy);
 float stripe=sin(r*1200.)*.5+.5;
 float brushed=sin(r*4200.)*.5+.5;
 float hub=smoothstep(.065,.085,r);
 ALBEDO=mix(vec3(.10,.11,.12),vec3(.22,.23,.24)*(0.83+stripe*.16+brushed*.04),hub);
 METALLIC=.82;
 ROUGHNESS=mix(.52,.31+.05*stripe,hub);
 SPECULAR=.46;
}
