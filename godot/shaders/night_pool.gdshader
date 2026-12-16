shader_type spatial;
// Night light on the ground, drawn as added light on a flat patch: the warm circle under every street lamp and
// the long white patch a car's headlights throw ahead. One cheap pass instead of hundreds of real lights, so the
// whole street glows at night on built-in graphics too (the real lights stay for the few lamps nearest you).
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float night = 0.0;
uniform float far_fade = 260.0;
varying vec3 local;
varying float dist;
varying float beam;

void vertex() {
	local = VERTEX;
	beam = INSTANCE_CUSTOM.x;
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float k;
	if (beam > 0.5) {
		// a headlight patch: bright just ahead of the car, widening and fading with distance
		float t = local.z + 0.5;
		float w = 0.32 + 0.68 * t;
		float side = 1.0 - smoothstep(0.55, 1.0, abs(local.x) * 2.0 / w);
		k = side * pow(1.0 - t, 1.4) * smoothstep(0.0, 0.08, t);
	} else {
		float d = length(local.xz) * 2.0;
		k = pow(clamp(1.0 - d, 0.0, 1.0), 2.0);
	}
	k *= night * (1.0 - smoothstep(far_fade * 0.6, far_fade, dist));
	ALBEDO = COLOR.rgb * k;
}
