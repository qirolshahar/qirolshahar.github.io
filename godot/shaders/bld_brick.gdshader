shader_type spatial;
render_mode cull_back;
// True red brick masonry photographed by Poly Haven; continuous 1.4 m repeat
// across independent physical facade bays, with tangent-normal mortar relief.
uniform sampler2D wall_c : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wall_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wall_r : filter_linear_mipmap,repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec3 n=normalize(wn);
 vec3 right=abs(n.z)>abs(n.x)?vec3(sign(n.z),0.0,0.0):vec3(0.0,0.0,-sign(n.x));
 vec2 uv=vec2(dot(wp,right),-wp.y)/1.4;
 ALBEDO=texture(wall_c,uv).rgb*vec3(.86,.88,.90);
 NORMAL_MAP=texture(wall_n,uv).rgb;
 NORMAL_MAP_DEPTH=.82;
 ROUGHNESS=mix(.68,.98,texture(wall_r,uv).r);
 SPECULAR=.19;
}
