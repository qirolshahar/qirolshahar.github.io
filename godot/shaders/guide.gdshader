shader_type spatial;
// the way to the mark, a band of light on the street: solid colour with bright edges, arrows running ahead
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
uniform vec4 tint : source_color = vec4(0.62, 0.26, 1.0, 1.0);
uniform float here = 0.0;
uniform float total = 1000.0;
varying float far_;

void vertex() {
	// a little towards the eye the farther it is, or the street would come through
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - w;
	far_ = length(to);
	VERTEX += to / max(far_, 0.1) * min(far_ * 0.012, 2.5);
}

void fragment() {
	float x = abs(UV.x);
	float s = UV.y;
	float v = fract((s + x * 1.35 - TIME * 3.0) / 6.0);
	float px = fwidth(s) / 6.0;
	float arrow = smoothstep(0.0, 0.03 + px, v) * (1.0 - smoothstep(0.24, 0.27 + px, v));
	arrow = mix(arrow, 0.25, smoothstep(0.15, 0.6, px));
	float rim = smoothstep(0.80, 0.86, x) * (1.0 - smoothstep(0.96, 1.0, x));
	vec3 c = mix(tint.rgb, vec3(1.0), max(arrow * 0.85 * (1.0 - smoothstep(0.62, 0.70, x)), rim * 0.55));
	float a = 0.62 + 0.3 * max(arrow, rim);
	a *= 1.0 - smoothstep(0.97, 1.0, x);
	a *= smoothstep(here + 1.5, here + 6.0, s);              // gone behind the player
	a *= 1.0 - smoothstep(total - 2.0, total, s);
	a *= 1.0 - 0.55 * smoothstep(250.0, 700.0, far_);
	ALBEDO = c;
	ALPHA = a;
}
