shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
// The glow of a lit traffic light: a card that faces the eye, never smaller than a few pixels, so that the colour is known
// from the far end of the street; it moves to the lamp that is on. By day weaker, by night wide.
uniform float clock = 0.0;
uniform float night = 0.0;
varying flat vec3 tint;
varying float edge;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float t = mod(clock + own.z + (own.y > 0.5 ? 18.0 : 0.0), 36.0);
	bool green = t < 13.0, amber = t >= 13.0 && t < 16.0;
	float wink = green ? (t < 10.0 ? 1.0 : step(fract(t), 0.55)) : amber ? step(fract(t * 2.0), 0.6) : 1.0;
	vec3 at = VERTEX;
	at.x -= UV2.x * own.w;
	at.y += green ? -0.36 : amber ? 0.0 : 0.36;
	vec3 w = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - w;
	float d = length(to);
	float face = dot(normalize(mat3(MODEL_MATRIX) * vec3(0.0, 0.0, 1.0)), to / max(d, 0.1));
	float size = max(mix(0.34, 0.75, night), d * mix(0.0100, 0.0110, night)) * step(0.02, face);
	w += to / max(d, 0.1) * 0.35;
	w += (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	tint = (green ? vec3(0.05, 1.0, 0.45) : amber ? vec3(1.0, 0.55, 0.05) : vec3(1.0, 0.06, 0.03)) * wink * smoothstep(0.02, 0.35, face);
	tint *= mix(1.15, 1.0, night) * mix(1.0, 1.7, smoothstep(40.0, 160.0, d)) * (1.0 - smoothstep(450.0, 690.0, d));
}

void fragment() {
	float r = length(UV);
	float g = max(1.0 - r, 0.0);
	ALBEDO = tint * (g * g * 0.55 + pow(g, 7.0) * 1.6);
}
