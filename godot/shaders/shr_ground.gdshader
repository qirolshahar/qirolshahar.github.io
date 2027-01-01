shader_type spatial;
render_mode unshaded, shadows_disabled;
// Shirin's ground by kinds: 0 lawn 1 pale paving 2 grey paving 3 asphalt 4 white line 5 yellow line 6 plaza 7 shrubs 8 kerb
// 9 cycle track 10 coral rubber 11 sand 12 blue-grey stone. UV: metres.
#include "res://shaders/shr_light.gdshaderinc"
#include "res://shaders/sam_cars.gdshaderinc"
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D amb : filter_linear, repeat_disable;
uniform vec4 amb_area;
uniform vec3 to_u;
uniform vec3 to_v;
varying vec3 wp;
varying vec4 haze;
varying flat float kind;
void vertex() {
	kind = floor(UV2.x);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(wp, CAMERA_POSITION_WORLD);
	// paint lies a hair above the asphalt and must not flicker into it from afar
	if (kind == 4.0 || kind == 5.0) {
		vec3 to = CAMERA_POSITION_WORLD - wp;
		VERTEX += to / length(to) * min(length(to) * 0.0035, 1.2);
	}
}
vec3 pic(vec2 p, float layer, float size) { return dec(texture(tex, vec3(p / size, layer)).rgb); }
void fragment() {
	vec2 q = wp.xz - here.xz;
	vec2 uv = vec2(dot(to_u.xy, q) + to_u.z, dot(to_v.xy, q) + to_v.z);
	float dist = distance(wp, CAMERA_POSITION_WORLD);
	float big = texture(noise, uv * 0.0061).r - 0.5;
	float mid = texture(noise, uv * 0.043).g - 0.5;
	float fine = texture(noise, uv * 0.31).b - 0.5;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 flat_n = cross(dFdx(wp), dFdy(wp));
	vec3 base;
	float w = max(fwidth(uv.x), fwidth(uv.y));
	if (kind == 0.0) {
		// a lawn people use: lush and dry patches, clover, bare spots along the paths, leaves that have come down
		vec3 g = mix(pic(uv, 7.0, 3.1), pic(uv.yx + 1.7, 7.0, 7.3), 0.45);
		float l = dot(g, vec3(0.3, 0.6, 0.1));
		float dry = smoothstep(0.50, 0.78, texture(noise, uv * 0.019 + 0.37).r + 0.35 * fine);
		float clover = smoothstep(0.56, 0.66, texture(noise, uv * 0.083 + 0.71).g);
		base = mix(vec3(l), g, 0.78) * vec3(0.63, 0.82, 0.52) * (1.0 + 0.95 * big + 0.55 * mid + 0.35 * fine);
		base = mix(base, l * vec3(0.86, 0.80, 0.42), dry * 0.55);
		base = mix(base, base * vec3(0.70, 0.86, 0.66), clover * 0.7);
		float bare = smoothstep(0.70, 0.80, texture(noise, uv * 0.031 + 0.13).b + 0.12 * fine);
		base = mix(base, vec3(0.17, 0.135, 0.090) * (1.0 + fine), bare * 0.5);
		vec2 lc = floor(uv * 3.1);
		float lh = dice(lc + 7.0);
		vec2 lo = fract(uv * 3.1) - 0.5 - 0.3 * (vec2(dice(lc + 1.0), dice(lc + 2.0)) - 0.5);
		float fall = step(0.93 - 0.12 * smoothstep(-0.1, 0.35, big), lh) * step(dot(lo, lo), 0.028) * smoothstep(0.12, 0.03, w);
		base = mix(base, mix(vec3(0.30, 0.16, 0.035), vec3(0.24, 0.075, 0.025), dice(lc + 5.0)), fall * 0.85);
	} else if (kind == 7.0) {
		base = mix(vec3(0.050, 0.095, 0.026), vec3(0.130, 0.185, 0.045), clamp(fine * 1.8 + 0.5, 0.0, 1.0));
		base = mix(base, mix(vec3(0.33, 0.07, 0.10), vec3(0.42, 0.24, 0.05), step(0.0, mid)), smoothstep(0.20, 0.34, fine) * step(0.02, big) * 0.8);
	} else if (kind == 1.0 || kind == 6.0) {
		vec2 c = kind == 1.0 ? vec2(0.9, 0.45) : vec2(0.6);
		vec2 r = vec2(uv.x + 0.45 * mod(floor(uv.y / c.y), 2.0), uv.y);
		vec2 f = abs(fract(r / c) - 0.5) * c;
		float seam = max(clamp((f.x - c.x * 0.5 + 0.006) / w + 0.5, 0.0, 1.0), clamp((f.y - c.y * 0.5 + 0.006) / w + 0.5, 0.0, 1.0)) * smoothstep(0.25, 0.04, w);
		float tone = dice(floor(r / c));
		base = (kind == 1.0 ? vec3(0.405, 0.390, 0.360) : vec3(0.430, 0.400, 0.345)) * (0.88 + 0.22 * tone * smoothstep(0.5, 0.1, w)) * (1.0 + 0.40 * big + 0.36 * mid + 0.24 * fine);
		// trodden and rained on: grey ways where most walk, dark spills, a slab that was put in later
		float tread = smoothstep(0.48, 0.70, texture(noise, uv * 0.027 + 0.19).g + 0.2 * mid);
		float spill = smoothstep(0.68, 0.76, texture(noise, uv * 0.21 + 0.4).r) * step(0.0, big + 0.05);
		base *= 1.0 - 0.20 * tread - 0.22 * spill;
		base = mix(base, base * vec3(1.10, 1.02, 0.90), step(0.965, tone));
		base *= 1.0 - 0.50 * seam;
	} else if (kind == 2.0) {
		vec3 g = pic(uv, 13.0, 2.4);
		float l = dot(g, vec3(0.33));
		base = vec3(l) * vec3(1.42, 1.41, 1.42) * (1.0 + 0.35 * big + 0.30 * mid);
		base *= mix(1.0, 0.80, step(0.86, fract(uv.y / 7.2)) * smoothstep(1.5, 0.4, w));
		base *= 1.0 - 0.18 * smoothstep(0.50, 0.72, texture(noise, uv * 0.034 + 0.6).g) - 0.16 * smoothstep(0.66, 0.76, texture(noise, uv * 0.19).r);
	} else if (kind == 3.0) {
		vec3 g = mix(pic(uv, 5.0, 3.6), pic(uv.yx, 0.0, 5.3), 0.4);
		base = vec3(dot(g, vec3(0.33))) * vec3(0.690, 0.735, 0.820) * (1.0 + 0.45 * big + 0.40 * mid);
		// wheels have polished two tracks in every lane, oil has dripped between them; here and there a patch of newer asphalt
		bool wide = (uv.y > 384.0 && uv.y < 422.0) || (uv.y > 664.0 && uv.y < 744.0) || (uv.y > 1050.0 && uv.y < 1071.0) || uv.y > 1206.0;
		vec2 a = wide ? uv : uv.yx;
		float cl = a.y < 640.0 && a.y > 0.0 && wide ? 403.0 : a.y < 760.0 && wide ? 704.0 : a.y < 1100.0 && wide ? 1060.5 : wide ? 1215.0 : uv.x < -450.0 ? -548.0 : uv.x < 0.0 ? -352.0 : uv.x < 450.0 ? 352.0 : 526.5;
		float d = abs(a.y - cl) - (cl == 704.0 ? 12.9 : cl == 403.0 ? 1.9 : 0.2);
		float ln = mod(d, 3.5) - 1.75;
		float inl = step(0.0, d) * step(d, cl == 403.0 || cl == 704.0 ? 10.5 : 7.0);
		float along = 0.6 + 0.8 * texture(noise, vec2(a.x * 0.006, a.y * 0.05)).r;
		base *= 1.0 - inl * along * (0.13 * exp(-pow((abs(ln) - 0.78) / 0.30, 2.0)) - 0.03) - inl * along * 0.10 * exp(-pow(ln / 0.24, 2.0));
		vec2 pc = floor(a / vec2(9.0, 3.5));
		vec2 pq = fract(a / vec2(9.0, 3.5));
		float ph = dice(pc + 11.0);
		float patch_ = step(0.955, ph) * step(0.12 + 0.3 * fract(ph * 91.0), pq.x) * step(pq.x, 0.9) * step(0.10, pq.y) * step(pq.y, 0.88);
		base *= 1.0 - 0.24 * patch_;
		float crack = 1.0 - smoothstep(0.0, 0.012 + w * 0.5, abs(texture(noise, a * vec2(0.021, 0.055) + 0.3).r - 0.5));
		base *= 1.0 - 0.22 * crack * smoothstep(0.10, 0.02, w) * step(0.0, big);
	} else if (kind == 4.0 || kind == 5.0) {
		float rub = smoothstep(0.50, 0.78, texture(noise, uv * 0.47).g + 0.25 * mid);
		base = (kind == 4.0 ? vec3(0.52, 0.52, 0.50) : vec3(0.56, 0.35, 0.040)) * (0.86 + 0.5 * mid);
		base = mix(base, vec3(0.115, 0.115, 0.118), rub * 0.62);
	} else if (kind == 9.0) {
		vec3 g = pic(uv, 5.0, 3.6);
		base = vec3(dot(g, vec3(0.33))) * vec3(1.75, 0.62, 0.55) * (1.0 + 0.45 * big + 0.40 * mid);
	} else if (kind == 10.0) {
		base = vec3(0.500, 0.096, 0.030) * (1.0 + 0.45 * big + 0.35 * mid + 0.20 * fine);
	} else if (kind == 13.0 || kind == 14.0) {
		// a ball court and a playground: rubber grains, worn pale where most of the running is
		base = kind == 13.0 ? vec3(0.050, 0.150, 0.300) : vec3(0.105, 0.270, 0.165);
		base *= 1.0 + 0.40 * big + 0.30 * mid + 0.55 * fine * smoothstep(0.10, 0.01, w);
		base = mix(base, vec3(dot(base, vec3(0.33))) * 1.5, 0.35 * smoothstep(0.52, 0.72, texture(noise, uv * 0.09 + 0.3).r));
	} else if (kind == 15.0) {
		// a bed: dark soil under chips of bark
		vec2 ch = floor(uv * vec2(19.0, 11.0) + 3.0 * mid);
		base = mix(vec3(0.060, 0.042, 0.028), vec3(0.190, 0.115, 0.062), dice(ch)) * (1.0 + 0.5 * big + 0.5 * fine);
	} else if (kind == 11.0) {
		base = vec3(0.52, 0.43, 0.29) * (1.0 + 0.30 * big + 0.35 * mid + 0.45 * fine);
	} else if (kind == 12.0) {
		vec2 f = abs(fract(uv / 0.6) - 0.5);
		base = vec3(0.115, 0.165, 0.245) * (0.82 + 0.36 * dice(floor(uv / 0.6))) * (1.0 + 0.4 * big + 0.3 * mid) * (1.0 - 0.4 * step(0.488, max(f.x, f.y)) * smoothstep(0.2, 0.04, w));
	} else {
		// (upright sides: every piece is flat; one light over the whole of it, no teeth)
		if (abs(n.y) < 0.6) n = normalize(flat_n) * sign(dot(flat_n, CAMERA_POSITION_WORLD - wp));
		base = vec3(0.40, 0.395, 0.375) * (1.0 + 0.35 * big + 0.4 * mid + 0.3 * fine);
		float along = dot(uv, vec2(abs(n.z) + 0.5 * n.y, abs(n.x) + 0.5 * n.y));
		base *= 1.0 - 0.35 * clamp((0.012 - abs(fract(along) - 0.5)) / w + 0.5, 0.0, 1.0) * smoothstep(0.3, 0.05, w);
		// along the river the lawn ends in an earthen bank below its edging, not in a concrete wall
		if (uv.y < 60.0 && abs(n.y) < 0.6) base = mix(base, mix(vec3(0.150, 0.125, 0.080), vec3(0.085, 0.125, 0.040), smoothstep(-0.1, 0.2, fine + mid)) * (1.0 + 0.6 * fine), smoothstep(0.14, 0.24, here.y + 2.6 - wp.y + 0.10 * mid));
	}
	vec2 a = texture(amb, (uv - amb_area.xy) / amb_area.zw).rg;
	float lam = max(dot(n, to_sun), 0.0) / to_sun.y;
	float s = sun_seen(wp, n, CAMERA_POSITION_WORLD);
	vec3 under = car_shade(wp);
	vec3 col = base * (sun_c * lam * s * under.x + (sky_c * (a.r * (kind == 0.0 ? 0.95 : 0.72) + 0.44) + sun_c * (kind == 0.0 ? 0.115 : 0.055) * (0.35 + 0.65 * a.r)) * under.y + lamp_c * a.g * 1.6 + under.z * vec3(1.0, 0.93, 0.80));
	if (wet > 0.0 && n.y > 0.6) col *= mix(1.0, 0.55, wet * step(0.5, kind));
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
