shader_type spatial;
render_mode cull_disabled;
// Actual modeled ceramic tesserae and glaze colors. A little diffuse sky fill
// keeps blue glaze legible in deep architectural shade, not artificial neon.
void fragment(){
 // Constant per-tile palette attribute, not a picture of a tile pattern.
 float rg=round(UV.x*65535.0);
 vec3 glaze=vec3(floor(rg/256.0)/255.0,mod(rg,256.0)/255.0,UV.y);
 // Original tessera colors and relief retained; tone the sunlight
 // response so white grout and cobalt glaze do not look fluorescent.
 float l=dot(glaze,vec3(.2126,.7152,.0722));
 ALBEDO=mix(glaze,vec3(l),.08)*.76;
 ROUGHNESS=.42;
 METALLIC=.0;
 SPECULAR=.20;
 EMISSION=glaze*.012;
}
