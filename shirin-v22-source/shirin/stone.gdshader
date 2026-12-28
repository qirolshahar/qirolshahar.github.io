shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint:source_color;
uniform sampler2D grain:source_color,repeat_enable,filter_linear_mipmap;
varying vec3 world;
varying vec3 wn;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec2 ab=abs(wn.y)>.6?world.xz:vec2(world.x+world.z,world.y);
 vec3 pattern=texture(grain,ab*.22).rgb;
 float ao=mix(.59,1.,smoothstep(.0,6.8,world.y));
 vec3 c=tint*(.62+.48*pattern);
 float joint=abs(fract((world.x+world.z)*.46)-.5);
 float seams=smoothstep(.0,.018,joint);
 c*=mix(.82+.18*seams,1.,smoothstep(.02,.11,fwidth(ab.x)));
 ALBEDO=c*ao*(wn.y<-.45?.53:1.);
 SPECULAR=.18;
 ROUGHNESS=.73;
}
