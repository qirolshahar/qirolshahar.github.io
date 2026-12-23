shader_type spatial;
// a surface that is not shown: every corner falls outside the picture
render_mode unshaded, shadows_disabled;
void vertex() { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
