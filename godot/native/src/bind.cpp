// Ties the visible model of a car to its net: long triangles are split, every vertex gets three nodes and two weights.
#include "crash.h"
#include "bind.h"
#include <atomic>
#include <thread>
#include <unordered_map>

namespace crash {

static inline bool glassy(int g) { return g == G_SCREEN || g == G_GLASS_L || g == G_GLASS_R || g == G_BACKLIGHT || g == G_SIDEGLASS; }

void Refined::split(const std::vector<V3> &p0, const int *idx, int ni, float limit) {
	pos = p0; index.assign(idx, idx + ni); from.clear(); base = (int)p0.size(); const float l2 = limit * limit;
	for (int pass = 0; pass < 7; pass++) {
		std::unordered_map<uint64_t, int> mid; std::vector<int> out; out.reserve(index.size() * 2); bool any = false;
		auto half = [&](int a, int b) -> int {
			if (len2(pos[a] - pos[b]) <= l2) return -1; uint64_t k = ((uint64_t)std::min(a, b) << 32) | (uint32_t)std::max(a, b); auto it = mid.find(k); if (it != mid.end()) return it->second;
			int n = (int)pos.size(); pos.push_back((pos[a] + pos[b]) * 0.5f); from.push_back(a); from.push_back(b); mid[k] = n; return n;
		};
		for (size_t t = 0; t + 2 < index.size(); t += 3) {
			int a = index[t], b = index[t + 1], c = index[t + 2], ab = half(a, b), bc = half(b, c), ca = half(c, a); auto put = [&](int x, int y, int z) { out.push_back(x); out.push_back(y); out.push_back(z); };
			int n = (ab >= 0) + (bc >= 0) + (ca >= 0); if (n) any = true;
			if (!n) put(a, b, c);
			else if (n == 3) { put(a, ab, ca); put(ab, b, bc); put(ca, bc, c); put(ab, bc, ca); }
			else if (n == 1) { if (ab >= 0) { put(a, ab, c); put(ab, b, c); } else if (bc >= 0) { put(a, b, bc); put(a, bc, c); } else { put(a, b, ca); put(b, c, ca); } }
			else {   // two edges: the corner between them, and the rest over its shorter diagonal
				int u, v, w, p, q; if (ab < 0) { u = c; v = a; w = b; p = ca; q = bc; } else if (bc < 0) { u = a; v = b; w = c; p = ab; q = ca; } else { u = b; v = c; w = a; p = bc; q = ab; }
				put(u, p, q); if (len2(pos[p] - pos[w]) < len2(pos[q] - pos[v])) { put(p, v, w); put(p, w, q); } else { put(p, v, q); put(v, w, q); }
			}
		}
		index.swap(out); if (!any || index.size() > 1500000) break;
	}
}

static V3 nearest(V3 p, V3 a, V3 b, V3 c, float &u, float &v) {   // closest point of a triangle, weights of b and c
	V3 ab = b - a, ac = c - a, ap = p - a; float d1 = dot(ab, ap), d2 = dot(ac, ap); if (d1 <= 0 && d2 <= 0) { u = v = 0; return a; }
	V3 bp = p - b; float d3 = dot(ab, bp), d4 = dot(ac, bp); if (d3 >= 0 && d4 <= d3) { u = 1; v = 0; return b; }
	float vc = d1 * d4 - d3 * d2; if (vc <= 0 && d1 >= 0 && d3 <= 0) { u = d1 / (d1 - d3); v = 0; return a + ab * u; }
	V3 cp = p - c; float d5 = dot(ab, cp), d6 = dot(ac, cp); if (d6 >= 0 && d5 <= d6) { u = 0; v = 1; return c; }
	float vb = d5 * d2 - d1 * d6; if (vb <= 0 && d2 >= 0 && d6 <= 0) { u = 0; v = d2 / (d2 - d6); return a + ac * v; }
	float va = d3 * d6 - d5 * d4; if (va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0) { v = (d4 - d3) / ((d4 - d3) + (d5 - d6)); u = 1 - v; return b + (c - b) * v; }
	float d = 1 / (va + vb + vc); u = vb * d; v = vc * d; return a + ab * u + ac * v;
}

void Binder::build(const Model &m) {
	M = &m; lo = v3(1e9f, 1e9f, 1e9f); V3 hi = -lo; for (V3 p : m.pos) { lo = v3(std::min(lo.x, p.x), std::min(lo.y, p.y), std::min(lo.z, p.z)); hi = v3(std::max(hi.x, p.x), std::max(hi.y, p.y), std::max(hi.z, p.z)); }
	lo -= v3(0.3f, 0.3f, 0.3f); hi += v3(0.3f, 0.3f, 0.3f); nx = (int)((hi.x - lo.x) / C) + 1; ny = (int)((hi.y - lo.y) / C) + 1; nz = (int)((hi.z - lo.z) / C) + 1; cells.assign((size_t)nx * ny * nz, {}); frame.assign((size_t)nx * ny * nz, {});
	for (int t = 0; t < m.nt; t++) {
		V3 a = m.pos[m.tri[3 * t]], b = m.pos[m.tri[3 * t + 1]], c = m.pos[m.tri[3 * t + 2]]; int i0[3], i1[3]; for (int k = 0; k < 3; k++) { float l = std::min(comp(a, k), std::min(comp(b, k), comp(c, k))), h = std::max(comp(a, k), std::max(comp(b, k), comp(c, k))); i0[k] = std::max(0, (int)((l - comp(lo, k)) / C)); i1[k] = (int)((h - comp(lo, k)) / C); }
		for (int x = i0[0]; x <= std::min(nx - 1, i1[0]); x++) for (int y = i0[1]; y <= std::min(ny - 1, i1[1]); y++) for (int z = i0[2]; z <= std::min(nz - 1, i1[2]); z++) cells[((size_t)x * ny + y) * nz + z].push_back(t);
	}
	{ double l = 0; for (int t = 0; t < m.nt; t++) for (int j = 0; j < 3; j++) l += len(m.pos[m.tri[3 * t + j]] - m.pos[m.tri[3 * t + (j + 1) % 3]]); edge = m.nt ? (float)(l / (3 * m.nt)) : 0.1f; }
	nearSkin.assign((size_t)nx * ny * nz, -1); { std::vector<uint8_t> sheet(m.nn, 0); for (int t = 0; t < m.nt; t++) if (!glassy(m.grp[t])) for (int j = 0; j < 3; j++) sheet[m.tri[3 * t + j]] = 1; std::vector<V3> nrm(m.nn, v3(0, 0, 0)); for (int t = 0; t < m.nt; t++) { const int *v = &m.tri[3 * t]; V3 n = cross(m.pos[v[1]] - m.pos[v[0]], m.pos[v[2]] - m.pos[v[0]]); for (int j = 0; j < 3; j++) nrm[v[j]] += n; } std::vector<int> id; for (int i = 0; i < m.nn; i++) if (sheet[i] && !(std::fabs(norm(nrm[i]).y) > 0.6f && m.pos[i].y < 0.3f * m.roof)) id.push_back(i);      // not the floor
		for (int x = 0; x < nx; x++) for (int y = 0; y < ny; y++) for (int z = 0; z < nz; z++) { V3 at = lo + v3((x + 0.5f) * C, (y + 0.5f) * C, (z + 0.5f) * C); float b = (REACH + 0.1f) * (REACH + 0.1f); int k = -1; for (int i : id) { float l = len2(m.pos[i] - at); if (l < b) { b = l; k = i; } } nearSkin[((size_t)x * ny + y) * nz + z] = k; } }
	stiff.clear(); for (int i = m.ns; i < m.nn; i++) stiff.push_back(i); if (stiff.size() < 3) for (int i = 0; i < m.nn; i++) stiff.push_back(i);
}

// kind 0 anything but glass, 1 glass; 2 more: a part of the left door, 4 more: of the right one
void Binder::vertex(V3 p, int kind, float out[4], Seen &sn) const {
	std::vector<int> &seen = sn.at; int &mark = sn.mark; if (seen.empty()) seen.assign(M->nt, 0);
	const bool glass = kind & 1; const int side = kind & 4 ? 1 : (kind & 2 ? -1 : 0);
	int bt = -1; float bd = 1e9f, bu = 0, bv = 0; const Model &m = *M; const float reach[3] = {0.06f, side ? 0.22f : 0.18f, side ? 0.5f : 0.32f};
	for (int ring = 0; ring < 3 && bt < 0; ring++) {
		float R = reach[ring]; int i0[3], i1[3]; for (int k = 0; k < 3; k++) { i0[k] = std::max(0, (int)((comp(p, k) - R - comp(lo, k)) / C)); i1[k] = (int)((comp(p, k) + R - comp(lo, k)) / C); } mark++;
		for (int x = i0[0]; x <= std::min(nx - 1, i1[0]); x++) for (int y = i0[1]; y <= std::min(ny - 1, i1[1]); y++) for (int z = i0[2]; z <= std::min(nz - 1, i1[2]); z++) for (int t : cells[((size_t)x * ny + y) * nz + z]) {
			if (seen[t] == mark) continue; seen[t] = mark; int g = m.grp[t]; bool gl = glassy(g); if (glass ? !gl : gl) continue; if (side && g != (side > 0 ? G_DOOR_R : G_DOOR_L) && g != (side > 0 ? G_GLASS_R : G_GLASS_L)) continue; float u, v; V3 a = m.pos[m.tri[3 * t]], b = m.pos[m.tri[3 * t + 1]], c = m.pos[m.tri[3 * t + 2]], q = nearest(p, a, b, c, u, v), d = p - q; float l = len(d); if (l > R || l >= bd) continue;
			if (l > 0.06f && !side) {   // further off only what hangs on the outside, and the lining of a door
				V3 n = norm(cross(b - a, c - a)); float o = dot(d, n) / l; bool door = g == G_DOOR_L || g == G_DOOR_R; if (!glass && !(o > 0.35f || (door && l < 0.18f && o < -0.35f))) continue; if (glass && l > 0.18f) continue;
			}
			bd = l; bt = t; bu = u; bv = v;
		}
	}
	int n[3]; float w1, w2; bool free = false;
	if (bt >= 0) { for (int j = 0; j < 3; j++) n[j] = m.tri[3 * bt + j]; w1 = bu; w2 = bv; }
	else {   // the inside of the car follows the frame around it, and gives way to the skin that is pushed in towards it
		float d[3] = {1e9f, 1e9f, 1e9f}; n[0] = n[1] = n[2] = stiff[0]; for (int i : stiff) { float l = len2(m.pos[i] - p); if (l < d[0]) { d[2] = d[1]; n[2] = n[1]; d[1] = d[0]; n[1] = n[0]; d[0] = l; n[0] = i; } else if (l < d[1]) { d[2] = d[1]; n[2] = n[1]; d[1] = l; n[1] = i; } else if (l < d[2]) { d[2] = l; n[2] = i; } }
		float w[3], s = 0; for (int j = 0; j < 3; j++) { w[j] = 1 / (d[j] + 0.0025f); s += w[j]; } for (int j = 0; j < 3; j++) w[j] /= s;
		int c[3]; for (int k = 0; k < 3; k++) c[k] = std::min((k == 0 ? nx : k == 1 ? ny : nz) - 1, std::max(0, (int)((comp(p, k) - comp(lo, k)) / C))); int q = nearSkin[((size_t)c[0] * ny + c[1]) * nz + c[2]];
		if (q >= 0) { float g = clampf(1 - len(m.pos[q] - p) / REACH, 0, 1); if (g > 0.02f) { float f = w[0] + w[1]; w[1] = w[0] / f * (1 - g); w[2] = (1 - g) - w[1]; n[2] = n[1]; n[1] = n[0]; n[0] = q; w[0] = g; } }
		w1 = w[1]; w2 = w[2]; free = true;
	}
	float a = std::floor(clampf(w1, 0, 1) * 2047 + 0.5f) + (free ? 4096 : 0), f = std::floor(clampf(w2, 0, 1) * 2047 + 0.5f) / 2048; out[0] = (float)n[0]; out[1] = (float)n[1]; out[2] = (float)n[2]; out[3] = a + f;
}

void Binder::all(const std::vector<V3> &p, int kind, float *out) const {   // shared among a few threads
	int n = (int)p.size(), k = n > 4000 ? std::min(4, std::max(1, (int)std::thread::hardware_concurrency())) : 1; std::atomic<int> next{0};
	auto work = [&] { Seen s; for (;;) { int a = next.fetch_add(1024); if (a >= n) return; for (int i = a; i < std::min(n, a + 1024); i++) vertex(p[i], kind, out + 4 * (size_t)i, s); } };
	std::vector<std::thread> men; for (int i = 1; i < k; i++) men.emplace_back(work); work(); for (auto &m : men) m.join();
}
}   // namespace crash
