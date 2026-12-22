shader_type spatial;
// A car seen from far away (cars_far/*.res, made by tools/fleet/far.py and tools/make_car_proxies.gd): one mesh, the
// colours of the car's own pictures in its vertex colours. The alpha of that colour says what the part is: 0.5 the
// paint, 0.25 a red lamp, 0.1 a white lamp, 0.75 a glossy part (a wrapped body, glass), 1.0 anything else.
render_mode cull_back, specular_schlick_ggx;

uniform vec4 paint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float night = 0.0;

void fragment() {
	float kind = COLOR.a;
	float is_paint = step(0.4, kind) * step(kind, 0.6);
	float glossy = step(0.6, kind) * step(kind, 0.9);
	float red = step(0.18, kind) * step(kind, 0.32);
	float white = step(kind, 0.15);
	vec3 own = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(own, paint.rgb, is_paint);
	METALLIC = 0.25 * is_paint + 0.4 * glossy;
	SPECULAR = mix(0.5, 0.3, glossy);
	ROUGHNESS = mix(0.62, 0.32, max(is_paint, glossy));
	EMISSION = own * (red * (0.25 + night * 1.6) + white * night * 3.5);
}
