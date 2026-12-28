shader_type spatial;
render_mode cull_disabled,unshaded,fog_disabled;
uniform sampler2D rock:source_color,repeat_enable,filter_linear_mipmap;
varying vec3 norm;
varying vec3 point;
void vertex(){
 point=VERTEX;
 norm=NORMAL;
}
void fragment(){
 vec3 n=normalize(norm)*sign(norm.y);
 float light=dot(n,normalize(vec3(.74,.39,.58)));
 float grit=texture(rock,UV).r;
 float height=smoothstep(16.,355.,point.y);
 vec3 low=mix(vec3(.17,.193,.163),vec3(.33,.32,.301),height);
 vec3 c=low*(.77+.24*light+.2*grit);
 vec3 haze=vec3(.56,.62,.685);
 float air=clamp(1.-exp(-length(VERTEX)*.00036),.28,.83);
 ALBEDO=mix(c,haze,air);
}
