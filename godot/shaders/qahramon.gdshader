shader_type spatial;
// The hero (v152): face, skin, ribbed vest and denim in one shader. Cloth carries a looseness in COLOR.r:
// the hem and the trouser legs flutter with his speed, on top of their spring bones.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform int kind = 0;            // 0 face, 1 skin, 2 vest, 3 denim and shoes
uniform float damp = 0.0;        // rain
uniform float sway = 0.0;        // 0 standing .. 1 sprinting
uniform float beat = 0.0;        // the step's own clock, so the folds go with the legs
varying float loose;

void vertex() {
	loose = kind >= 2 ? COLOR.r : 0.0;
	if (kind >= 2 && sway > 0.001) {
		float s = max(length(MODEL_MATRIX[0].xyz), 1e-5);   // the skeleton is in centimetres
		vec3 p = VERTEX * s;
		float w = sin(p.y * 34.0 + beat * 2.0 + p.x * 9.0) + 0.6 * sin(p.y * 57.0 - beat * 3.0 + p.z * 23.0);
		VERTEX += NORMAL * w * loose * sway * (kind == 2 ? 0.0034 : 0.0026) / s;
	}
}

void fragment() {
	vec4 t = texture(col, UV);
	vec3 b = texture(nor, UV).rgb;
	float near = 1.0 - smoothstep(1.2, 6.0, length(VERTEX));
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.6 + 0.4, 0.0, 1.0);
	float wet = damp * up;
	float face = clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	if (kind == 2) {
		// ribbed cotton: 2.5 mm ribs, gone before they could shimmer
		float u = UV.x * 420.0;
		float fade = 1.0 - smoothstep(0.18, 0.55, fwidth(u));
		float edge = smoothstep(0.012, 0.03, UV.y);
		b.x += sin(u * 6.2831853) * 0.24 * fade * edge;
		float lint = texture(grain, UV * vec2(9.0, 6.0)).r - 0.5;
		float ao = t.r;
		vec3 c = vec3(0.70, 0.69, 0.672) * mix(vec3(0.42, 0.43, 0.46), vec3(1.0), smoothstep(0.12, 0.92, ao));
		c *= 1.0 - 0.16 * (0.5 + 0.5 * cos(u * 6.2831853)) * fade * edge + lint * 0.05 * near;
		ALBEDO = c * (1.0 - 0.22 * wet);
		NORMAL_MAP = b;
		NORMAL_MAP_DEPTH = 1.0 + 0.5 * sway;
		ROUGHNESS = 0.86 - 0.3 * wet;
		SPECULAR = 0.22;
		EMISSION = c * (0.018 + 0.05 * pow(1.0 - face, 4.0));
	} else if (kind == 3) {
		float twill = texture(grain, UV * vec2(23.0, 31.0)).r - 0.5;
		b.xy += twill * 0.10 * near;
		ALBEDO = t.rgb * vec3(1.03, 1.0, 0.95) * (1.0 + twill * 0.30 * near) * (1.0 - 0.35 * wet);
		NORMAL_MAP = b;
		NORMAL_MAP_DEPTH = 1.1 + 0.4 * sway * loose;
		ROUGHNESS = 0.88 - 0.35 * wet;
		SPECULAR = 0.2;
		EMISSION = t.rgb * 0.03 * pow(1.0 - face, 3.0);
	} else {
		float eye = kind == 0 ? step(UV.x, 0.152) * step(0.848, UV.y) : 0.0;
		float g = texture(grain, UV * 7.0).r - 0.5;
		float v = dot(t.rgb, vec3(0.3, 0.6, 0.1));
		float hairy = 1.0 - smoothstep(0.02, 0.11, v);          // beard, brows, ink: matt
		b.xy += g * 0.045 * near * (1.0 - eye);
		vec3 c = t.rgb * (1.0 + g * 0.06 * near * (1.0 - eye));
		c = mix(mix(vec3(v), c, 0.80) * vec3(0.95, 0.99, 1.02), c, eye);     // v161: skin, not terracotta
		ALBEDO = c * (1.0 - 0.07 * wet);
		NORMAL_MAP = b;
		NORMAL_MAP_DEPTH = eye > 0.5 ? 0.0 : 0.9;
		ROUGHNESS = mix(mix(0.52, 0.72, hairy) + g * 0.12 - 0.22 * wet, 0.06, eye);
		SPECULAR = mix(0.36 - 0.16 * hairy, 0.5, eye);
		// light that has gone through the skin comes back warm, most where it is seen at a slant
		EMISSION = c * vec3(1.0, 0.72, 0.58) * (0.028 + 0.075 * pow(1.0 - face, 3.0)) * (1.0 - hairy * 0.8) * (1.0 - eye);
		BACKLIGHT = c * vec3(0.16, 0.06, 0.035) * (1.0 - eye);
	}
}
