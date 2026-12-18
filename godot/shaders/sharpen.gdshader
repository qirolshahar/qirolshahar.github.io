// Contrast-adaptive sharpening: brings back the crisp edges and texture detail that anti-aliasing and
// texture filtering soften, without halos. One cheap full-screen pass (5 reads per pixel).
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec3 n = texture(screen_tex, SCREEN_UV + vec2(0.0, -px.y)).rgb;
	vec3 s = texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb;
	vec3 e = texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb;
	vec3 w = texture(screen_tex, SCREEN_UV + vec2(-px.x, 0.0)).rgb;
	vec3 mn = min(c, min(min(n, s), min(e, w)));
	vec3 mx = max(c, max(max(n, s), max(e, w)));
	vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(1e-4)), 0.0, 1.0));
	vec3 wgt = -amp * (0.19 * amount);
	vec3 res = (c + (n + s + e + w) * wgt) / (1.0 + 4.0 * wgt);
	// Soften isolated subpixel highlights without smearing the HUD or broad edges.
	vec3 mean = (n+s+e+w)*0.25;
	float outlier = length(c-mean);
	res = mix(res, mean, 0.24 * smoothstep(0.14,0.55,outlier));
	COLOR = vec4(clamp(res, 0.0, 1.0), 1.0);
}
