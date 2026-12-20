shader_type spatial;
// A car seen from far away (cars_far/*.res, made by tools/make_car_proxies.gd): one mesh, each part's colour in
// its vertex colour. The alpha of that colour says what the part is: 0.5 the paint, 0.25 a red lamp, 0.1 a
// white lamp, 1.0 anything else in its own fixed colour.
render_mode cull_back, specular_schlick_ggx;

uniform vec4 paint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float night = 0.0;

void fragment() {
	float kind = COLOR.a;
	float is_paint = step(0.4, kind) * step(kind, 0.6);
	float red = step(0.18, kind) * step(kind, 0.32);
	float white = step(kind, 0.15);
	ALBEDO = mix(COLOR.rgb, paint.rgb, is_paint);
	METALLIC = 0.25 * is_paint;
	ROUGHNESS = mix(0.62, 0.32, is_paint);
	EMISSION = COLOR.rgb * (red * (0.25 + night * 1.6) + white * night * 3.5);
}
