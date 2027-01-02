// Car against car, the wind, water and magnet of some tests, and what the game is shown.
#include "crash.h"

namespace crash {

void Car::bounds() {
	V3 a = v3(1e9f, 1e9f, 1e9f), b = -a; auto in = [&](V3 p, float r) { a = v3(std::min(a.x, p.x - r), std::min(a.y, p.y - r), std::min(a.z, p.z - r)); b = v3(std::max(b.x, p.x + r), std::max(b.y, p.y + r), std::max(b.z, p.z + r)); };
	if (soft) { for (int i = 0; i < nn; i++) if (nodeOn[i]) in(xyz(X[i]), 0); }
	else { M3 R = mat(H.q); for (int k = 0; k < 8; k++) in(H.x + mul(R, v3(k & 1 ? hi.x : lo.x, k & 2 ? hi.y : lo.y, k & 4 ? hi.z : lo.z)), 0); }
	for (int k = 0; k < 4; k++) in(wh[k].b.x, wh[k].r); boxA = a; boxB = b;
}

static const float GAP = 0.072f;
void World::meet(float reach) {
	touches.clear(); static thread_local std::vector<int> na, nb, head, next;
	for (size_t ia = 0; ia < cars.size(); ia++) for (size_t ib = ia + 1; ib < cars.size(); ib++) {
		Car &A = cars[ia], &B = cars[ib]; V3 off = B.O - A.O; if (len(A.H.x - B.H.x - off) > A.R0 + B.R0 + reach + (A.soft || B.soft ? 6.0f : 0.0f)) continue;
		A.bounds(); B.bounds(); float r = reach + GAP; V3 a = v3(std::max(A.boxA.x, B.boxA.x + off.x) - r, std::max(A.boxA.y, B.boxA.y + off.y) - r, std::max(A.boxA.z, B.boxA.z + off.z) - r), b = v3(std::min(A.boxB.x, B.boxB.x + off.x) + r, std::min(A.boxB.y, B.boxB.y + off.y) + r, std::min(A.boxB.z, B.boxB.z + off.z) + r);
		if (a.x >= b.x || a.y >= b.y || a.z >= b.z) continue;
		touches.emplace_back(); Touch &T_ = touches.back(); T_.a = (int)ia; T_.b = (int)ib; na.clear(); nb.clear();
		auto inside = [&](V3 p) { return p.x > a.x && p.x < b.x && p.y > a.y && p.y < b.y && p.z > a.z && p.z < b.z; };
		std::vector<V3> pa, pb; for (int i = 0; i < A.nn; i++) if (A.nodeOn[i]) { V3 p = A.place(i); if (inside(p)) { na.push_back(i); pa.push_back(p); } } for (int i = 0; i < B.nn; i++) if (B.nodeOn[i]) { V3 p = B.place(i) + off; if (inside(p)) { nb.push_back(i); pb.push_back(p); } }
		// nodes against nodes, by a grid
		float cell = r; int nx = std::min(96, (int)((b.x - a.x) / cell) + 1), ny = std::min(64, (int)((b.y - a.y) / cell) + 1), nz = std::min(64, (int)((b.z - a.z) / cell) + 1); head.assign((size_t)nx * ny * nz, -1); next.assign(nb.size(), -1);
		auto at = [&](V3 p, int &x, int &y, int &z) { x = std::min(nx - 1, std::max(0, (int)((p.x - a.x) / cell))); y = std::min(ny - 1, std::max(0, (int)((p.y - a.y) / cell))); z = std::min(nz - 1, std::max(0, (int)((p.z - a.z) / cell))); };
		for (size_t k = 0; k < nb.size(); k++) { int x, y, z; at(pb[k], x, y, z); int h = (x * ny + y) * nz + z; next[k] = head[h]; head[h] = (int)k; }
		for (size_t k = 0; k < na.size(); k++) { int x, y, z; at(pa[k], x, y, z); for (int dx = std::max(0, x - 1); dx <= std::min(nx - 1, x + 1); dx++) for (int dy = std::max(0, y - 1); dy <= std::min(ny - 1, y + 1); dy++) for (int dz = std::max(0, z - 1); dz <= std::min(nz - 1, z + 1); dz++) for (int q = head[(dx * ny + dy) * nz + dz]; q >= 0; q = next[q]) if (len2(pa[k] - pb[q]) < r * r && T_.i.size() < 60000) { T_.i.push_back(na[k]); T_.j.push_back(nb[q]); } }
		// nodes of one against the wheels and the engine of the other
		for (int w = 0; w < 5; w++) {
			if (w == 4 ? (B.engOn && B.engQ.w > -2) : true) { V3 c = (w < 4 ? B.wh[w].b.x : B.eng.x) + off; float R = (w < 4 ? B.wh[w].r + 0.1f : len(B.engHalf())) + reach; for (size_t k = 0; k < na.size(); k++) if (len2(pa[k] - c) < R * R) T_.wa[w].push_back(na[k]); }
			if (w == 4 ? A.engOn : true) { V3 c = w < 4 ? A.wh[w].b.x : A.eng.x; float R = (w < 4 ? A.wh[w].r + 0.1f : len(A.engHalf())) + reach; for (size_t k = 0; k < nb.size(); k++) if (len2(pb[k] - c) < R * R) T_.wb[w].push_back(nb[k]); }
		}
	}
}

static inline V3 speedOf(const Car &c, int i, V3 p) { return c.soft || c.island[i] ? xyz(c.V[i]) : c.H.at(p); }
static inline float lightness(const Car &c, int i, V3 p, V3 n) { if (c.soft || c.island[i]) return c.X[i].w; V3 rn = cross(p - c.H.x, n); return 1 / c.H.m + dot(rn, c.H.invI(rn)); }
static inline void push(Car &c, int i, V3 p, V3 J) { if (c.soft || c.island[i]) add(c.V[i], J * c.X[i].w); else c.H.kick(J, p); c.Jsum += J; }

// A node of car c against a wheel or the engine of car o. off: from o's local origin to c's.
static void nodeOnBody(Car &c, int i, Car &o, int w, V3 off, float dt) {
	V3 p = c.place(i), n; float d; Rigid &b = w < 4 ? o.wh[w].b : o.eng; V3 q = p - (b.x + off); M3 R = mat(b.q);
	if (w < 4) {
		V3 a = col(R, 2); float r = o.wh[w].r - 0.02f - o.wh[w].crushed, hw = o.wh[w].hw, s = dot(q, a), ds = std::fabs(s) - hw; if (ds >= 0) return; V3 rad = q - a * s; float rr = len(rad), dr = rr - r; if (dr >= 0) return;
		if (dr >= ds) { d = -dr; n = rad * (1 / std::max(rr, 1e-5f)); } else { d = -ds; n = a * (s > 0 ? 1.0f : -1.0f); }
	} else {
		V3 l = tmul(R, q), h = o.engHalf(); float dx = std::fabs(l.x) - h.x, dy = std::fabs(l.y) - h.y, dz = std::fabs(l.z) - h.z; if (dx >= 0 || dy >= 0 || dz >= 0) return;
		if (dx >= dy && dx >= dz) { d = -dx; n = col(R, 0) * (l.x > 0 ? 1.0f : -1.0f); } else if (dy >= dz) { d = -dy; n = col(R, 1) * (l.y > 0 ? 1.0f : -1.0f); } else { d = -dz; n = col(R, 2) * (l.z > 0 ? 1.0f : -1.0f); }
	}
	V3 bv = w == 4 && !o.soft ? o.H.at(b.x) : b.v; float vn = dot(speedOf(c, i, p) - bv, n), want = std::min(std::max(0.0f, d - 0.003f) * 0.06f / dt, 1.2f); if (vn >= want) return;
	float bm = w == 4 && !o.soft ? o.H.m : b.m, j = (want - vn) / (lightness(c, i, p, n) + 1 / bm); push(c, i, p, n * j);
	if (w == 4 && !o.soft) o.H.kick(n * -j, p - off); else { b.v -= n * (j / b.m); b.w -= b.invI(cross(q, n * j)) * 0.5f; } o.Jsum -= n * j;
}

void World::between(float dt) {
	for (Touch &q : touches) {
		Car &A = cars[q.a], &B = cars[q.b]; V3 off = B.O - A.O;
		if (!A.soft || !B.soft) {   // a fast touch melts both before it is resolved: otherwise two stiff blocks would stop each other at once
			float best = 0; V3 where = {0, 0, 0};
			for (size_t k = 0; k < q.i.size(); k++) { int i = q.i[k], j = q.j[k]; if (!A.nodeOn[i] || !B.nodeOn[j]) continue; V3 pa = A.place(i), pb = B.place(j) + off, d = pb - pa; float l2 = len2(d); if (l2 >= GAP * GAP || l2 < 1e-10f) continue; float vn = -dot(speedOf(B, j, pb - off) - speedOf(A, i, pa), d) / std::sqrt(l2); if (vn > best) { best = vn; where = pa; } }
			if (best > T.thaw) for (Car *c : {&A, &B}) if (!c->soft) { if (c->firstHit < 0) c->firstHit = (float)t; c->hitSpeed = std::max(c->hitSpeed, best); if (c == &A || A.soft) c->say(*this, EV_HIT, c == &A ? where : where - off, c->H.v, best); c->melt(); }
		}
		for (size_t k = 0; k < q.i.size(); k++) {
			int i = q.i[k], j = q.j[k]; if (!A.nodeOn[i] || !B.nodeOn[j]) continue; V3 pa = A.place(i), pb = B.place(j) + off, d = pb - pa; float l2 = len2(d); if (l2 >= GAP * GAP || l2 < 1e-10f) continue;
			float l = std::sqrt(l2); V3 n = d * (1 / l), u = speedOf(B, j, pb - off) - speedOf(A, i, pa); float vn = dot(u, n), want = std::min((GAP - l) * 0.04f / dt, 1.0f); if (vn >= want) continue;
			float w = lightness(A, i, pa, n) + lightness(B, j, pb - off, n), s = (want - vn) / w; V3 t = u - n * vn; float tl = len(t); V3 J = n * s; if (tl > 1e-5f) J -= t * (std::min(0.3f * s, tl / w * 0.5f) / tl); push(B, j, pb - off, J); push(A, i, pa, -J);
		}
		for (int w = 0; w < 5; w++) { for (int i : q.wa[w]) if (A.nodeOn[i]) nodeOnBody(A, i, B, w, off, dt); for (int j : q.wb[w]) if (B.nodeOn[j]) nodeOnBody(B, j, A, w, -off, dt); }
	}
}

void World::gather() {
	for (Car &c : cars) {
		for (size_t k = 0; k < c.pushed.size() && k < shapes.size(); k++) { shapes[k].J += c.pushed[k]; shapes[k].work += c.pushWork[k]; }
		for (Event &e : c.said) if (events.size() < 400) events.push_back(e); c.said.clear();
	}
}

// ---------------------------------------------------------------- water, wind, magnet
static const int ROW_OF = 8; static const float ROW_UP = 1.40f;      // the same in lab/live_yard.gd
static V3 fieldAt(const Field &f, D3 p, V3 v, float &lift) {   // acceleration of a piece of metal at p moving with v
	lift = 0;
	if (f.kind == 1) {   // the wave: front at a, moving at b, c high
		float back = f.a - (float)p.x, h = f.c * clampf(back / 2.5f, 0, 1) * clampf(1.05f - back / 90.0f, 0.25f, 1); if (back < 0 || p.y > h) return v3(0, 0, 0);
		float s = (float)(p.x * 1.7 + p.z * 2.3), deep = clampf((h - (float)p.y) / 1.5f, 0.2f, 1); V3 u = v3(f.b * 1.04f, 2.2f * std::sin(s) + 1.5f, 2.0f * std::cos(s * 0.7f)); lift = 24.0f * deep; return (u - v) * (3.4f * deep);
	}
	if (f.kind == 2) {   // the whirl: centre a, b; wind speed c; radius d
		V3 r = v3((float)(p.x - f.a), 0, (float)(p.z - f.b)); float l = len(r) + 0.01f, k = l < f.d ? l / f.d : std::pow(f.d / l, 0.62f), up = std::exp(-l * l / (f.d * f.d * 2.6f)) * clampf((46 - (float)p.y) / 12, 0, 1); r = r * (1 / l);
		V3 u = (v3(-r.z, 0, r.x) * k - r * (0.42f * std::min(1.0f, k * 1.2f))) * f.c + v3(0, 0.62f * f.c * up, 0), q = u - v; float s = len(q); return q * (s * f.e);
	}
	if (f.kind == 3 && f.e > 0) {   // the magnet: face at (a, c, b), pull d (m/s2 close to the face)
		V3 r = v3((float)(f.a - p.x), (float)(f.c - p.y), (float)(f.b - p.z)); float l = len(r) + 0.3f; return r * (f.d / l * clampf(1.6f - l / 9.0f, 0, 1)) - v * 0.5f;
	}
	if (f.kind == 5) {   // a row of magnets over the road: the first at a, b apart, faces c high, the first one's pull d (m/s2 on this car, held to its face), each next a third stronger; e: 1 + the one that is switched off
		int k = (int)std::lround((p.x - f.a) / f.b); if (k < 0 || k >= ROW_OF || k + 1 == (int)f.e) return v3(0, 0, 0);
		V3 r = v3((float)(f.a + k * f.b - p.x), (float)(f.c - p.y), (float)-p.z); float l = len(r) + 0.05f, q = l / 3.2f, near_ = 1 / ((1 + q * q) * std::sqrt(1 + q * q)), pull = f.d * std::pow(ROW_UP, (float)k) * near_;
		float hang = clampf(r.y / 1.2f, 0, 1);      // what has reached the face is no longer driven through it
		return v3(r.x / l, r.y / l * hang, r.z / l) * pull - v3(v.x, v.y * 0.6f, v.z) * std::min(6.0f, 0.045f * pull);      // the currents in the sheet metal brake what flies past
	}
	return v3(0, 0, 0);
}
void Car::field(World &W, float dt) {
	(void)dt; if (!W.field.kind) return; float up; Field f = W.field; if (f.kind == 5) { float m = H.m; for (Wheel &w : wh) m += w.b.m; f.d *= 1000 / m; }      // the magnet has one pull for every car, in kN: the heavy one feels it less
	if (f.kind == 2) f.e = 0.67f * 0.82f * M->length * M->roof / H.m;      // the wind has hold of a car's side: the tall and light one flies first
	if (soft) { for (int i = 0; i < nn; i++) if (nodeOn[i]) { V3 a = fieldAt(f, O + xyz(X[i]), xyz(V[i]), up); a.y += up; add(F[i], a * mass[i]); } if (engOn) { V3 a = fieldAt(f, O + eng.x, eng.v, up); a.y += up * 0.2f; eng.f += a * eng.m; } }
	else { M3 R = mat(H.q); for (int k = 0; k < 8; k++) { V3 p = H.x + mul(R, v3(k & 1 ? hi.x : lo.x, k & 2 ? hi.y : lo.y, k & 4 ? hi.z : lo.z)); V3 a = fieldAt(f, O + p, H.at(p), up); a.y += up; H.force(a * (H.m * 0.125f), p); } }
	for (int k = 0; k < 4; k++) { V3 a = fieldAt(f, O + wh[k].b.x, wh[k].b.v, up); a.y += up; wh[k].b.v += a * dt; }
}

// ---------------------------------------------------------------- for the display
void Car::state(std::vector<float> &o) {
	V3 c; Q q; if (soft) { fit(); c = fitC; q = fitQ; } else { q = H.q; c = H.x + mul(mat(q), seatC); fitC = c; fitQ = q; }
	V3 v = frameV(), w = H.w; o.assign(120, 0); auto p3 = [&](int k, V3 a) { o[k] = a.x; o[k + 1] = a.y; o[k + 2] = a.z; }; auto p4 = [&](int k, Q a) { o[k] = a.x; o[k + 1] = a.y; o[k + 2] = a.z; o[k + 3] = a.w; }; auto pw = [&](int k, V3 a) { o[k] = (float)(O.x + a.x); o[k + 1] = (float)(O.y + a.y); o[k + 2] = (float)(O.z + a.z); };
	o[0] = soft; pw(1, c); p4(4, q); p3(8, v); p3(11, w); o[14] = g; o[15] = force; o[16] = peakG; o[17] = peak; o[18] = work; o[19] = rpm; o[20] = steer; o[21] = reverse; o[22] = (float)brokenBeams; o[23] = (float)islands; o[24] = engDead; o[25] = roofOff; o[26] = softTime; o[27] = change; o[28] = hitSpeed; o[29] = drift;
	o[30] = glassCrack[G_SCREEN]; o[31] = glassGone[G_GLASS_L]; o[32] = glassGone[G_GLASS_R]; o[33] = glassGone[G_BACKLIGHT]; o[34] = glassGone[G_SIDEGLASS]; o[35] = grip_; pw(36, H.x); o[39] = (float)partsOff;
	for (int k = 0; k < 4; k++) { Wheel &s = wh[k]; int b = 40 + 18 * k; pw(b, s.b.x); p4(b + 3, s.b.q); o[b + 7] = s.on; o[b + 8] = (float)(s.flat + 2 * s.both); o[b + 9] = s.crushed; p3(b + 10, s.dent); o[b + 13] = s.load; o[b + 14] = s.slip; o[b + 15] = s.slipA; o[b + 16] = s.ground; o[b + 17] = dot(s.b.w, col(mat(s.b.q), 2)); }
	pw(112, eng.x); p4(115, soft || engQ.w == 9 ? eng.q : norm(mul(H.q, engQ))); o[119] = engQ.w == 9;
}

// Per node: place in the car's frame and wear (8 more: gone); turn of the metal around it.
// How deep the body was driven in on each side: of the skin that lay outermost there, what the hardest hit part of it moved
// (a few stray points do not count). A nose driven in pulls the frame of reference along, that share is given back.
void Car::depths(const float *p, float out[4]) const {
	float hi = -1e9f, lo = 1e9f, hw = M->width * 0.5f, top_ = M->roof; std::vector<float> d[5]; for (int n = 0; n < nn; n++) { float x = M->pos[n].x; hi = std::max(hi, x); lo = std::min(lo, x); }
	for (int n = 0; n < nn; n++) {
		if (!nodeOn[n] || island[n]) continue; V3 s = M->pos[n], u = v3(p[4 * n], p[4 * n + 1], p[4 * n + 2]) - s; if (!okv(u) || len2(u) > 25) continue;
		bool low = s.y < 0.62f * top_; if (low && s.x > hi - 0.30f) d[0].push_back(-u.x); if (low && s.x < lo + 0.30f) d[1].push_back(u.x);
		if (s.y > 0.2f * top_ && s.y < 0.72f * top_ && std::fabs(s.x) < 0.42f * M->length) { if (s.z < -hw + 0.16f) d[2].push_back(u.z); if (s.z > hw - 0.16f) d[3].push_back(-u.z); }
		if (s.y > 0.90f * top_) d[4].push_back(-u.y);
	}
	float v[5]; for (int k = 0; k < 5; k++) { v[k] = 0; if (d[k].size() < 6) continue; std::sort(d[k].begin(), d[k].end()); size_t n = d[k].size(), a = (size_t)(0.88f * n), b = std::max(a + 1, (size_t)(0.96f * n)); for (size_t i = a; i < b; i++) v[k] += d[k][i]; v[k] /= (float)(b - a); }
	for (int k = 0; k < 4; k += 2) { float most = std::max(v[k], v[k + 1]), least = std::min(v[k], v[k + 1]); if (least < 0.4f * most) { most += std::max(least, 0.0f); if (v[k] > v[k + 1]) { v[k] = most; v[k + 1] = 0; } else { v[k + 1] = most; v[k] = 0; } } }
	out[0] = std::max(0.0f, v[0]); out[1] = std::max(0.0f, v[1]); out[2] = v[2] > v[3] ? -std::max(0.0f, v[2]) : std::max(0.0f, v[3]); out[3] = std::max(0.0f, v[4]);
}
void Car::nodes(float *pos, float *turn) {
	M3 R = mat(fitQ); static thread_local std::vector<V3> l, r0; static thread_local std::vector<M3> A; static thread_local std::vector<float> wear, cnt; l.resize(nn); wear.assign(nn, 0); cnt.assign(nn, 0); A.assign(nn, M3{{{0, 0, 0}, {0, 0, 0}, {0, 0, 0}}}); std::vector<uint8_t> live(nn, 0); if (isPane.empty()) { isPane.assign(nn, 1); for (int t = 0; t < M->nt; t++) { int g = M->grp[t]; if (!(g == G_SCREEN || g == G_GLASS_L || g == G_GLASS_R || g == G_BACKLIGHT || g == G_SIDEGLASS)) for (int j = 0; j < 3; j++) isPane[M->tri[3 * t + j]] = 0; } }
	for (int i = 0; i < nn; i++) l[i] = soft || island[i] ? tmul(R, xyz(X[i]) - fitC) : loc[i] - seatC;
	auto outer = [&](M3 &m, V3 a, V3 b) { m.r[0] += b * a.x; m.r[1] += b * a.y; m.r[2] += b * a.z; };
	for (int t = 0; t < M->nt; t++) if (triOn[t]) {
		const int *v = &M->tri[3 * t]; V3 a = l[v[0]], b = l[v[1]], c = l[v[2]], p = M->pos[v[0]], q = M->pos[v[1]], s = M->pos[v[2]]; V3 e0 = b - a, e1 = c - b, e2 = a - c, f0 = q - p, f1 = s - q, f2 = p - s; V3 n = cross(e0, c - a), m = cross(f0, s - p); float k = 12.0f; (void)k;
		float ln = len(n), lm = len(m); n = n * (lm > 0 && ln > 0 ? std::sqrt(lm) / ln : 0); m = m * (lm > 0 ? 1 / std::sqrt(lm) : 0);
		live[v[0]] = live[v[1]] = live[v[2]] = 1; M3 x = {{{0, 0, 0}, {0, 0, 0}, {0, 0, 0}}}; outer(x, n, m); M3 g0 = x, g1 = x, g2 = x; outer(g0, e0, f0); outer(g0, e2, f2); outer(g1, e0, f0); outer(g1, e1, f1); outer(g2, e1, f1); outer(g2, e2, f2); const M3 *g[3] = {&g0, &g1, &g2};
		for (int j = 0; j < 3; j++) for (int d = 0; d < 3; d++) A[v[j]].r[d] += g[j]->r[d];
	}
	for (int e = 0; e < ne; e++) {
		if (eType[e] == 255) { float w = std::min(ew[e], 1.5f); if (std::isfinite(w)) { wear[ea[e]] += w; wear[eb[e]] += w; cnt[ea[e]]++; cnt[eb[e]]++; } }
		else if (eOn[e] && eType[e] < B_WELD) { V3 d = l[eb[e]] - l[ea[e]], f = M->pos[eb[e]] - M->pos[ea[e]]; for (int i : {ea[e], eb[e]}) if (i >= ns) { outer(A[i], d, f); live[i] = 1; } }
	}
	for (int h = 0; h < nh; h++) if (hEdge[h] >= 0) { float w = std::min(2.0f, std::fabs(h0[h] - h0r[h])) * 0.5f; wear[ha[h]] += w; wear[hb[h]] += w; }
	for (int i = 0; i < nn; i++) {
		if (i >= ns) { A[i].r[0].x += 0.004f; A[i].r[1].y += 0.004f; A[i].r[2].z += 0.004f; }
		if (live[i]) extract(A[i], nq[i], 4); float w = cnt[i] > 0 ? wear[i] / cnt[i] : 0; w = 1 - std::exp(-2.6f * w); if (i < ns && !live[i] && isPane[i]) w += 8;
		pos[4 * i] = l[i].x; pos[4 * i + 1] = l[i].y; pos[4 * i + 2] = l[i].z; pos[4 * i + 3] = w; Q q = nq[i]; turn[4 * i] = q.x; turn[4 * i + 1] = q.y; turn[4 * i + 2] = q.z; turn[4 * i + 3] = q.w;
	}
}
}   // namespace crash
