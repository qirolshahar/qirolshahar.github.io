shader_type spatial;
// The soft glow round a lit lamp, headlight or tail light at night: a small sprite that always faces the camera,
// added over the scene. Car lights only glow towards the side they shine to (INSTANCE_CUSTOM: the way they face).
render_mode world_vertex_coords, blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float night = 0.0;
uniform float far_fade = 420.0;
varying float face;
varying float dist;

void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	float sz = length(MODEL_MATRIX[0].xyz);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 to_cam = normalize(cam - wpos);
	face = 1.0;
	if (INSTANCE_CUSTOM.w > 0.5) {
		face = smoothstep(-0.1, 0.5, dot(normalize(INSTANCE_CUSTOM.xyz), to_cam));
	}
	dist = length(cam - wpos);
	// pulled a little towards the camera so the lamp's own glass does not cut the glow
	vec3 p = wpos + to_cam * sz * 0.35 + INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) * sz + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y) * sz;
	VERTEX = p;
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float k = pow(clamp(1.0 - d, 0.0, 1.0), 2.4) * 0.9 + pow(clamp(1.0 - d, 0.0, 1.0), 12.0) * 1.2;
	k *= night * face * (1.0 - smoothstep(far_fade * 0.6, far_fade, dist));
	ALBEDO = COLOR.rgb * k;
}
