shader_type spatial;
// Clipped shrubs and hedges: a mound wearing a picture of real sprigs (tools/bake_hedge.py), laid on from three sides.
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaves_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 flower : source_color = vec3(0.80, 0.33, 0.46);
uniform float flowers = 0.0;
uniform float night = 0.0;

varying vec3 wpos;
varying vec3 wn;
varying float hgt;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the mounds are squashed: the true normal divides by the stretch of each axis (instances are not corrected for that)
	vec3 ax = MODEL_MATRIX[0].xyz, ay = MODEL_MATRIX[1].xyz, az = MODEL_MATRIX[2].xyz;
	wn = ax * (NORMAL.x / dot(ax, ax)) + ay * (NORMAL.y / dot(ay, ay)) + az * (NORMAL.z / dot(az, az));
	hgt = VERTEX.y;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 p = wpos * 0.95;
	vec3 col = texture(leaves, p.zy).rgb * w.x + texture(leaves, p.xz + 0.37).rgb * w.y + texture(leaves, p.xy + 0.71).rgb * w.z;
	vec2 ax = texture(leaves_n, p.zy).rg * 2.0 - 1.0;
	vec2 ay = texture(leaves_n, p.xz + 0.37).rg * 2.0 - 1.0;
	vec2 az = texture(leaves_n, p.xy + 0.71).rg * 2.0 - 1.0;
	vec3 bump = vec3(0.0, -ax.y, ax.x) * w.x + vec3(ay.x, 0.0, ay.y) * w.y + vec3(az.x, -az.y, 0.0) * w.z;
	// no two mounds quite alike, darker at the foot
	float patch_ = 0.5 + 0.25 * sin(wpos.x * 1.7 + wpos.z * 0.9) + 0.25 * sin(wpos.z * 2.3 - wpos.x * 0.6);
	col *= mix(vec3(0.74, 0.86, 0.80), vec3(1.0, 0.98, 0.86), patch_) * mix(0.45, 1.0, smoothstep(0.0, 0.62, hgt));
	if (flowers > 0.0) {
		// blossoms: small round spots on a jittered grid
		vec2 g = (abs(n.y) > 0.6 ? wpos.xz : vec2(wpos.x + wpos.z, wpos.y)) * 9.0;
		vec2 id = floor(g);
		vec2 h = fract(sin(vec2(dot(id, vec2(127.1, 311.7)), dot(id, vec2(269.5, 183.3)))) * 43758.5453);
		float d = length(fract(g) - 0.3 - 0.4 * h);
		float on = step(0.80, fract(h.x * 7.3 + h.y * 3.1)) * step(0.3, hgt);
		col = mix(col, flower * (0.7 + 0.5 * h.x), on * (1.0 - smoothstep(0.19, 0.24, d)));
	}
	float luma=dot(col,vec3(0.2126,0.7152,0.0722));
	col=mix(col,vec3(luma)*vec3(0.82,1.00,0.73),0.28)*0.57;
	ALBEDO = mix(col, col * vec3(0.66, 0.72, 0.9), night);
	ROUGHNESS = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + bump * 0.9, 0.0)).xyz);
	BACKLIGHT = vec3(0.045, 0.065, 0.026) * (1.0 - 0.8 * night);
}
