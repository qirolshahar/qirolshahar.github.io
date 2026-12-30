shader_type spatial;
// a column of light over the marked place, seen over the roofs
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, fog_disabled;
uniform vec4 tint : source_color = vec4(0.62, 0.26, 1.0, 1.0);
varying float h;

void vertex() {
	vec3 w = MODEL_MATRIX[3].xyz;
	float d = length(CAMERA_POSITION_WORLD - w);
	VERTEX.xz *= 1.0 + d * 0.006;                            // no thinner than a few pixels from afar
	h = VERTEX.y / 60.0 + 0.5;
}

void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = mix(tint.rgb, vec3(1.0), 0.25) * f * f * pow(1.0 - h, 1.6) * (0.85 + 0.15 * sin(TIME * 3.0));
}
