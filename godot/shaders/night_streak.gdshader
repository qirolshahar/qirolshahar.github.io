shader_type spatial;
// A street lamp mirrored in the wet road at night: a long soft band of light on the asphalt running from under the
// lamp toward the camera, brightest where the mirror image of the lamp head falls. Turned toward the camera in
// the vertex stage (world space, like the lamp halos), so one flat quad per lamp; added light, drawn only while the roads are wet after dark.
render_mode blend_add, depth_draw_never, unshaded, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;

uniform float k = 0.0;          // night x wet
uniform float far_fade = 170.0;
uniform float head_h = 8.6;     // the lamp head over the road
uniform float eye_h = 1.7;

varying float facing_tail;
varying float across;
varying float along;
varying float mirror;
varying float dist;
varying float lamp_d;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec2 d = cam.xz - o.xz;
	float L = length(d);
	vec2 dir = L > 0.01 ? d / L : vec2(0.0, 1.0);
	vec2 perp = vec2(-dir.y, dir.x);
	float eh = max(cam.y - o.y, 0.3);
	lamp_d = L;
	// where the lamp head's mirror image meets the road, seen from the camera
	bool rear=INSTANCE_CUSTOM.w>0.5;
	float height=rear?0.79:head_h;
	facing_tail=rear?smoothstep(0.15,0.82,dot(INSTANCE_CUSTOM.xz,dir)):1.0;
	mirror = L * height / (height + eh);
	float len = min(mirror + 6.0, max(L - 1.0, 1.0));
	along = UV.x * len;
	float sx = UV.y - 0.5;
	across = sx * 2.0;
	// narrower toward the camera, so the band reads as a streak and not as a cone of light
	float w = ((rear?0.61:0.52) + L * 0.009) * mix(1.0, 0.3, UV.x);
	VERTEX = o + vec3(dir.x * along + perp.x * sx * w, 0.0, dir.y * along + perp.y * sx * w);
	NORMAL = vec3(0.0, 1.0, 0.0);
	dist = length(cam - VERTEX);
	// a lamp out of range, or standing higher than the eye (uphill), mirrors nothing the camera can see here:
	// fold its quad to nothing, or a whole hillside of lamps would pile their bands up in front of the camera
	if (L > far_fade || cam.y - o.y < 0.8) {
		VERTEX = o;
		lamp_d = 1e4;
	}
}

void fragment() {
	float side = exp(-across * across * 3.0);
	float spread = 0.3 * mirror + 2.0;
	float x = (along - mirror) / spread;
	float a = exp(-x * x * 1.6);
	float f = 1.0 - smoothstep(far_fade * 0.5, far_fade, lamp_d);
	// many lamps in a row line up their streaks: keep each one faint, and never let a bad value through
	float grit=0.73+0.16*sin(41.0*along+3.1*across)+0.11*sin(79.4*along-2.0*across);
	float v = side * a * k * f * 0.56 * facing_tail * mix(grit,0.76,smoothstep(0.02,0.1,fwidth(along)));
	if (!(v >= 0.0)) {
		v = 0.0;
	}
	ALBEDO = clamp(COLOR.rgb * min(v, 0.5), vec3(0.0), vec3(0.5));
}
