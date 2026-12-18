shader_type spatial;
// v75 rain: thousands of thin falling drops in a box around the camera. Each drop is one small quad of a
// MultiMesh; where it is, how fast it falls and how the wind slants it all come from its own number and TIME,
// so the CPU does nothing per drop. The box wraps around the camera, so the drops stay put in the world while
// you move through them. A drop is drawn as the short streak it leaves in a twentieth of a second, as a camera
// sees rain; near drops are wider and softer, far ones a hairline.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;

uniform vec3 cam_pos = vec3(0.0);
uniform vec3 box = vec3(18.0, 12.0, 18.0);     // half sizes of the rain box
uniform float amount = 1.0;                     // 0..1 share of the drops falling
uniform vec2 wind = vec2(1.2, 0.5);             // m/s
uniform vec3 tint : source_color = vec3(0.75, 0.78, 0.84);
uniform float bright = 1.0;
uniform float shutter = 0.05;

varying float v_a;

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	float on = step(h1(id + 0.37), amount);
	float sp = 7.0 + 3.0 * h1(id + 3.3);
	vec3 seed = vec3(h1(id), h1(id + 1.7), h1(id + 9.1)) * box * 2.0;
	vec3 vel = vec3(wind.x, -sp, wind.y);
	vec3 base = seed + vel * TIME;
	vec3 p = cam_pos + mod(base - cam_pos + box, box * 2.0) - box;
	vec3 d = normalize(vel);
	vec3 toc = cam_pos - p;
	float dist = length(toc);
	vec3 side = normalize(cross(d, toc / max(dist, 0.001)));
	float len = sp * shutter * (0.8 + 0.4 * h1(id + 5.5));
	float w = 0.0045 + 0.0014 * dist;
	// fade out at the box's edge and very close to the lens
	float edge = 1.0 - smoothstep(0.7, 1.0, max(abs(p.x - cam_pos.x) / box.x, abs(p.z - cam_pos.z) / box.z));
	edge *= 1.0 - smoothstep(0.75, 1.0, abs(p.y - cam_pos.y) / box.y);
	v_a = on * edge * smoothstep(0.5, 1.6, dist) * (0.55 + 0.45 * h1(id + 7.7));
	// the quad's own corner from its UV (the instances carry no transform of their own)
	vec2 cn = vec2(UV.x - 0.5, 0.5 - UV.y);
	VERTEX = p + d * cn.y * len + side * cn.x * w * on;
}

void fragment() {
	float across = UV.x * 2.0 - 1.0;
	float side = exp(-across * across * 3.5);
	float along = smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.75, 1.0, UV.y));
	float a = side * along * v_a * 0.32;
	if (a < 0.004) {
		discard;
	}
	ALBEDO = tint * bright;
	ALPHA = a;
}
