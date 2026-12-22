shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D street:source_color,filter_linear_mipmap,repeat_enable;
uniform float daylight=1.;
varying vec3 housing;
void vertex(){housing=VERTEX;}
void fragment(){
 vec2 p=vec2(abs(housing.z)-.654,housing.y-.721);
 float a=atan(p.y,p.x);
 float r=length(p);
 float grooves=cos(a*36.)*(1.-smoothstep(.04,.14,fwidth(a)));
 vec3 n=normalize(NORMAL);
 vec3 ray=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,n),0.)).xyz;
 vec2 uv=vec2(atan(ray.x,-ray.z)/6.2831853+.5,.5-asin(clamp(ray.y,-1.,1.))/3.14159265);
 float bowl=1.-smoothstep(.068,.092,r);
 uv.y+=.042*grooves+.09*sin(91.*r);
 vec3 env=textureLod(street,uv,1.7).rgb;
 float rim=1.-smoothstep(.001,.0035,abs(r-.071));
 float facet=.65+.35*grooves;
 ALBEDO=vec3(.37,.40,.43)*(.54+.46*bowl);
 METALLIC=.88;
 ROUGHNESS=.19;
 EMISSION=daylight*(env*env*facet*(.28+.42*bowl)+vec3(.32)*rim);
}
