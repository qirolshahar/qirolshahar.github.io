shader_type spatial;
render_mode cull_disabled,specular_disabled;
uniform sampler2D turf:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D earth:source_color,repeat_enable,filter_linear_mipmap;
uniform vec3 tone:source_color;
uniform bool farmland=false;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 q=mat2(vec2(.87,.493),vec2(-.493,.87))*p;
 float broad=texture(earth,q*.004).g;
 float flecks=texture(turf,p*.024).g;
 vec3 grass=texture(turf,p*.26).rgb;
 float row=sin(q.y*2.+broad*1.2)*.075/(1.+fwidth(q.y)*.8);
 vec3 colour=mix(vec3(.066,.147,.06),vec3(.16,.226,.08),smoothstep(.25,.88,broad+.24*flecks));
 if(farmland)colour=mix(colour,tone,.49)*(1.+row);
 ALBEDO=colour*(.43+1.23*grass+.38*flecks);
 ROUGHNESS=.98;
}
