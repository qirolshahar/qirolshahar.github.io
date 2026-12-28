shader_type spatial;
varying float placeholder;
void vertex(){
 placeholder=step(.27,VERTEX.y)*step(VERTEX.y,.91);
}
void fragment(){
 if(placeholder>.5)discard;
 ALBEDO=vec3(.12,.116,.112);
 METALLIC=.6;
 ROUGHNESS=.4;
}
