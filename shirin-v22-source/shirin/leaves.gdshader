shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap,specular_disabled;
uniform sampler2D leaves:source_color,filter_linear_mipmap,repeat_disable;
varying float level;
varying float palette;
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 palette=fract(sin(dot(root.xz,vec2(.32,.86)))*241.);
 level=smoothstep(1.4,10.,VERTEX.y);
 vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float wave=sin(pos.x*.53+TIME*1.3)+sin(pos.z*.74+TIME*1.72);
 VERTEX.x+=wave*.045*level;
 VERTEX.z+=sin(TIME*2.15+pos.x*.38)*level*.036;
 NORMAL=normalize(mix(NORMAL,normalize(VERTEX-vec3(0.,4.,0.)),.78));
}
void fragment(){
 vec4 tex=texture(leaves,UV);
 ALPHA=tex.a;
 ALPHA_SCISSOR_THRESHOLD=.49;
 vec3 tint=mix(vec3(.26,.34,.22),vec3(.52,.46,.19),palette);
 float scatter=.92+.16*fract(palette*17.+floor(UV.x*2.)*.3);
 ALBEDO=tex.rgb*tint*mix(.68,1.24,level)*scatter;
 EMISSION=ALBEDO*.135;
 BACKLIGHT=ALBEDO*.36;
 ROUGHNESS=.87;
}
