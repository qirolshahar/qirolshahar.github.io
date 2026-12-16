shader_type spatial;
// v75: a lightning bolt (and the glow it lights in the clouds). Bright, added on top, never fogged away;
// the strength flickers from scripts/rainfx.gd the way a real strike does (two or three strokes).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float k = 0.0;
uniform vec3 color : source_color = vec3(0.7, 0.74, 1.0);
uniform bool round_glow = false;

void fragment() {
	float a;
	if (round_glow) {
		float r = length(UV * 2.0 - 1.0);
		a = pow(max(1.0 - r, 0.0), 2.2) * 0.55;
	} else {
		// UV.x across the ribbon: a white-hot core in a blue glow; COLOR.a: thinner branches are dimmer
		float x = abs(UV.x * 2.0 - 1.0);
		a = (exp(-x * x * 60.0) * 2.0 + exp(-x * x * 5.0) * 0.28) * COLOR.a;
	}
	ALBEDO = mix(color, vec3(1.0), clamp(a - 0.8, 0.0, 1.0)) * a * k;
}
