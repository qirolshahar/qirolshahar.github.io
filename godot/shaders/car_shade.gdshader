shader_type spatial;
// The shadow of a near car: only its light far copy is drawn into the shadow map, drawn in a little so that it
// lies under the car's real surface and does not speckle it.
render_mode unshaded, cull_disabled;

void vertex() {
	VERTEX -= NORMAL * 0.018;
}

void fragment() {
	ALBEDO = vec3(0.0);
}
