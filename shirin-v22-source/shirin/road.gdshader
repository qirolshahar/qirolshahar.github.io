shader_type spatial;
render_mode cull_disabled;
uniform sampler2D paving:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D bump:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D aggregate:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool stripe=false;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=world.xz;
 vec3 base=texture(paving,p*.185).rgb;
 vec3 pebbles=texture(aggregate,p*.84).rgb;
 float stain=texture(paving,p*.019).r;
 float dist=abs(p.y-214.83);
 float groove=abs(abs(dist-2.27)-.81);
 float wear=(1.-smoothstep(.09,.37,groove))*(1.-smoothstep(3.4,4.5,dist));
 float value=(.62*base.r+.22*pebbles.r+.16*stain);
 ALBEDO=vec3(.72,.735,.75)*value*(1.-.185*wear);
 if(stripe){
  ALBEDO=vec3(.71,.695,.625)*(.69+.41*pebbles.r);
  ALBEDO*=.81+.19*smoothstep(.05,.25,stain);
 }
 vec2 wave=texture(bump,p*.185).rg*2.-1.;
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(wave.x,0.,wave.y)*.25);
 ROUGHNESS=clamp(.79+stain*.12-wear*.16,.45,.94);
 SPECULAR=.24;
}
