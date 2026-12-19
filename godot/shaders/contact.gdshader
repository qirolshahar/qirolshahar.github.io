// Short-range ambient occlusion for the GL renderer. Draw over opaque colour
// before rain, glass and HUD. Disjoint objects must not cast screen-space halos.
shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// Godot 4.4 GL declares the depth sampler after helper functions.
// Sample in fragment() and pass the value into the reconstruction.
vec3 position_at(vec2 uv, float depth, mat4 inv_proj) {
	// GL clip space is -1 to 1, including with reversed Z.
	vec4 pos = inv_proj * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
	return pos.xyz / max(pos.w, 0.00001);
}

void fragment() {
	vec3 p = position_at(SCREEN_UV, textureLod(depth_tex, SCREEN_UV, 0.0).r, INV_PROJECTION_MATRIX);
	vec3 n = cross(dFdx(p), dFdy(p));
	n *= inversesqrt(max(dot(n,n), 1e-14));
	if (dot(n,p) > 0.0) n = -n;
	float z = -p.z;
	if (z > 55.0 || z < 0.06) discard;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float radius = min(0.62, 0.14 + 0.045 * z);
	float projected = clamp(0.5 * radius * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y / z, 2.0, 40.0);
	// Opposing taps on a golden-angle spiral. Align rays with the sampled pixel centres.
	vec2 axis = vec2(0.949, 0.316);
	float occ = 0.0;
	for (int i = 0; i < 6; i++) {
		float scale = (float(i) + 0.5) / 6.0;
		vec2 offset = round(axis * (1.0 + projected * scale * scale)) * px;
		for (int j = 0; j < 2; j++) {
			vec2 uv = clamp(SCREEN_UV + (j == 0 ? offset : -offset), px*0.5, vec2(1.0) - px*0.5);
			vec3 v = position_at(uv, textureLod(depth_tex, uv, 0.0).r, INV_PROJECTION_MATRIX) - p;
			float d2 = dot(v,v);
			float weight = max(0.0, 1.0 - d2 / (radius * radius));
			occ += max(0.0, (dot(n,v) - 0.0015) * inversesqrt(d2 + 1e-6) - 0.075) * weight;
		}
		axis = mat2(vec2(-0.73737,0.67549),vec2(-0.67549,-0.73737)) * axis;
	}
	ALBEDO = vec3(0.009,0.012,0.017);
	ALPHA = min(0.42, occ * 0.145) * (1.0 - smoothstep(22.0,55.0,z));
}
