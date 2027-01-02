// Small vector types of the live crash solver.
#pragma once
#include <cmath>
#include <cstdint>
#include <cstring>
#include <algorithm>
#include <vector>
#include <xmmintrin.h>
#include <emmintrin.h>
#include <smmintrin.h>

struct V3 { float x, y, z; };
static inline V3 v3(float x, float y, float z) { return {x, y, z}; }
static inline V3 operator+(V3 a, V3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V3 operator-(V3 a, V3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V3 operator-(V3 a) { return {-a.x, -a.y, -a.z}; }
static inline V3 operator*(V3 a, float s) { return {a.x * s, a.y * s, a.z * s}; }
static inline V3 operator*(float s, V3 a) { return {a.x * s, a.y * s, a.z * s}; }
static inline void operator+=(V3 &a, V3 b) { a.x += b.x; a.y += b.y; a.z += b.z; }
static inline void operator-=(V3 &a, V3 b) { a.x -= b.x; a.y -= b.y; a.z -= b.z; }
static inline float dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V3 cross(V3 a, V3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static inline float len2(V3 a) { return dot(a, a); }
static inline float len(V3 a) { return std::sqrt(dot(a, a)); }
static inline V3 norm(V3 a) { float l = len(a); return l > 1e-12f ? a * (1.0f / l) : v3(0, 0, 0); }
static inline float clampf(float x, float a, float b) { return x < a ? a : (x > b ? b : x); }
static inline float comp(V3 a, int i) { return i == 0 ? a.x : (i == 1 ? a.y : a.z); }
static inline bool okv(V3 a) { return std::isfinite(a.x) && std::isfinite(a.y) && std::isfinite(a.z); }

struct D3 { double x, y, z; };
static inline D3 operator+(D3 a, V3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V3 operator-(D3 a, D3 b) { return {(float)(a.x - b.x), (float)(a.y - b.y), (float)(a.z - b.z)}; }

struct M3 { V3 r[3]; };   // rows
static inline V3 mul(const M3 &m, V3 v) { return {dot(m.r[0], v), dot(m.r[1], v), dot(m.r[2], v)}; }
static inline V3 tmul(const M3 &m, V3 v) { return m.r[0] * v.x + m.r[1] * v.y + m.r[2] * v.z; }   // transpose times v
static inline V3 col(const M3 &m, int i) { return {comp(m.r[0], i), comp(m.r[1], i), comp(m.r[2], i)}; }
static inline M3 mul(const M3 &a, const M3 &b) { M3 o; for (int i = 0; i < 3; i++) o.r[i] = b.r[0] * a.r[i].x + b.r[1] * a.r[i].y + b.r[2] * a.r[i].z; return o; }
static inline M3 transpose(const M3 &m) { return {{col(m, 0), col(m, 1), col(m, 2)}}; }
static inline M3 ident() { return {{{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}}; }
static inline M3 inverse(const M3 &m) {
	V3 a = cross(m.r[1], m.r[2]), b = cross(m.r[2], m.r[0]), c = cross(m.r[0], m.r[1]);
	float d = dot(m.r[0], a); float s = std::fabs(d) > 1e-20f ? 1.0f / d : 0.0f;
	return {{{a.x * s, b.x * s, c.x * s}, {a.y * s, b.y * s, c.y * s}, {a.z * s, b.z * s, c.z * s}}};
}

struct Q { float x, y, z, w; };
static inline Q qid() { return {0, 0, 0, 1}; }
static inline Q mul(Q a, Q b) { return {a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w, a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z}; }
static inline Q conj(Q q) { return {-q.x, -q.y, -q.z, q.w}; }
static inline Q norm(Q q) { float s = 1.0f / std::sqrt(q.x * q.x + q.y * q.y + q.z * q.z + q.w * q.w + 1e-30f); return {q.x * s, q.y * s, q.z * s, q.w * s}; }
static inline M3 mat(Q q) {
	float x = q.x, y = q.y, z = q.z, w = q.w;
	return {{{1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)}, {2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)}, {2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)}}};
}
static inline Q rotv(V3 w) {   // rotation vector to quaternion
	float a = len(w); if (a < 1e-9f) return norm(Q{w.x * 0.5f, w.y * 0.5f, w.z * 0.5f, 1});
	float s = std::sin(a * 0.5f) / a; return {w.x * s, w.y * s, w.z * s, std::cos(a * 0.5f)};
}
static inline Q turn(Q q, V3 w, float dt) { return norm(mul(rotv(w * dt), q)); }
static inline Q quat(const M3 &m) {
	float t = m.r[0].x + m.r[1].y + m.r[2].z; Q q;
	if (t > 0) { float s = std::sqrt(t + 1.0f) * 2; q = {(m.r[2].y - m.r[1].z) / s, (m.r[0].z - m.r[2].x) / s, (m.r[1].x - m.r[0].y) / s, 0.25f * s}; }
	else if (m.r[0].x > m.r[1].y && m.r[0].x > m.r[2].z) { float s = std::sqrt(1.0f + m.r[0].x - m.r[1].y - m.r[2].z) * 2; q = {0.25f * s, (m.r[0].y + m.r[1].x) / s, (m.r[0].z + m.r[2].x) / s, (m.r[2].y - m.r[1].z) / s}; }
	else if (m.r[1].y > m.r[2].z) { float s = std::sqrt(1.0f + m.r[1].y - m.r[0].x - m.r[2].z) * 2; q = {(m.r[0].y + m.r[1].x) / s, 0.25f * s, (m.r[1].z + m.r[2].y) / s, (m.r[0].z - m.r[2].x) / s}; }
	else { float s = std::sqrt(1.0f + m.r[2].z - m.r[0].x - m.r[1].y) * 2; q = {(m.r[0].z + m.r[2].x) / s, (m.r[1].z + m.r[2].y) / s, 0.25f * s, (m.r[1].x - m.r[0].y) / s}; }
	return norm(q);
}
// Rotation part of A (columns = deformed axes), refined from a warm start (Mueller et al. 2016).
static inline void extract(const M3 &A, Q &q, int it) {
	for (int k = 0; k < it; k++) {
		M3 R = mat(q); V3 om = {0, 0, 0}; float d = 0;
		for (int i = 0; i < 3; i++) { V3 r = col(R, i), a = col(A, i); om += cross(r, a); d += dot(r, a); }
		om = om * (1.0f / (std::fabs(d) + 1e-9f)); if (len2(om) < 1e-14f) break;
		q = norm(mul(rotv(om), q));
	}
}
struct alignas(16) N4 { float x, y, z, w; };
static inline V3 xyz(const N4 &a) { return {a.x, a.y, a.z}; }
static inline void put(N4 &a, V3 v) { a.x = v.x; a.y = v.y; a.z = v.z; }
static inline void add(N4 &a, V3 v) { a.x += v.x; a.y += v.y; a.z += v.z; }
