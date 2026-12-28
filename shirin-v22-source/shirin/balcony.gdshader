shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D district:source_color,filter_linear_mipmap,repeat_enable;
uniform bool guardrail=false;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 n=normalize(NORMAL);
 vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
 vec2 uv=vec2(.5+atan(r.x,r.z)/6.283185,.5-asin(clamp(r.y,-1.,1.))/3.141593);
 vec3 env=textureLod(district,uv,2.).rgb;
 float f=pow(1.-abs(dot(n,VIEW)),3.);
 float side=dot(mat3(INV_VIEW_MATRIX)*n,normalize(vec3(.61,.45,.56)));
 float seam=fract(dot(world.xz,vec2(.59,.67)));
 float rail=mix(.66,1.,smoothstep(.0,.035,seam));
 vec3 base=guardrail?vec3(.081,.123,.152):vec3(.137,.127,.105);
 ALBEDO=(base*(.68+.36*max(side,0.))+env*vec3(.17,.20,.23)*(.55+f))*rail;
}
