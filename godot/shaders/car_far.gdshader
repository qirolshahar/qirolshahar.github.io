shader_type spatial;
// A car seen from far away (cars_far/*.res, made by tools/fleet/far.py and tools/make_car_proxies.gd): one mesh, the
// colours of the car's own pictures in its vertex colours. The alpha of that colour says what the part is: 0.5 the
// paint, 0.25 a red lamp, 0.1 a white lamp, 0.75 a wrapped body, 0.7 glass, 0.9 bare metal, 1.0 anything else. The mirrored
// street comes over it as over the near car (car_gloss.gdshader).
render_mode cull_back, specular_schlick_ggx;

uniform vec4 paint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float night = 0.0;
uniform float metal = 0.3;
uniform float rough = 0.28;

void fragment() {
	float kind = COLOR.a;
	float is_paint = step(0.4, kind) * step(kind, 0.6);
	float glossy = step(0.6, kind) * step(kind, 0.8);
	float bare = step(0.85, kind) * step(kind, 0.95);
	float red = step(0.18, kind) * step(kind, 0.32);
	float white = step(kind, 0.15);
	vec3 own = pow(COLOR.rgb, vec3(2.2));
	float pane = step(0.66, kind) * step(kind, 0.72);          // through a window one sees a dim cabin, not black
	ALBEDO = mix(own, paint.rgb, is_paint) * (1.0 + 1.2 * pane);
	METALLIC = metal * is_paint + 0.3 * glossy + 0.9 * bare;
	SPECULAR = mix(0.5, 0.3, glossy);
	ROUGHNESS = mix(mix(0.62, 0.32, max(glossy, bare)), rough, is_paint);
	CLEARCOAT = 0.8 * is_paint;
	CLEARCOAT_ROUGHNESS = 0.1;
	EMISSION = own * (red * (1.1 + night * 1.6) + white * night * 3.5);
}
