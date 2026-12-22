// Contact: sheet metal, engine and wheels against the obstacles, against each other and against other cars.
#include "crash.h"

namespace crash {

static inline float stairTop(const Shape &s, int i) { return ((int)s.h.x - 1 - i) * 0.18f; }      // the last step lies at the height of s.c
static const float STAIR_X = 8.0f, STAIR_W = 0.68f;

// A point of the car against one obstacle: is it inside, how deep, and which way out. c: centre in the car's local frame.
bool probe(const Shape &s, V3 c, V3 p, float r, V3 &n, float &d) {
	V3 q = p - c;
	if (s.type == Shape::BOX) {
		V3 l = tmul(s.R, q); float dx = std::fabs(l.x) - s.h.x - r, dy = std::fabs(l.y) - s.h.y - r, dz = std::fabs(l.z) - s.h.z - r; if (dx >= 0 || dy >= 0 || dz >= 0) return false;
		if (dx >= dy && dx >= dz) { d = -dx; n = col(s.R, 0) * (l.x > 0 ? 1.0f : -1.0f); } else if (dy >= dz) { d = -dy; n = col(s.R, 1) * (l.y > 0 ? 1.0f : -1.0f); } else { d = -dz; n = col(s.R, 2) * (l.z > 0 ? 1.0f : -1.0f); }
		return true;
	}
	if (s.type == Shape::CYL) {
		V3 l = tmul(s.R, q); float rr = std::sqrt(l.x * l.x + l.z * l.z), dr = rr - s.h.x - r, dy = std::fabs(l.y) - s.h.y - r; if (dr >= 0 || dy >= 0) return false;
		if (dr >= dy) { d = -dr; float k = 1.0f / std::max(rr, 1e-6f); n = mul(s.R, v3(l.x * k, 0, l.z * k)); } else { d = -dy; n = col(s.R, 1) * (l.y > 0 ? 1.0f : -1.0f); }
		return true;
	}
	if (s.type == Shape::LOOP) {   // h.x radius, h.y half width, h.z sideways shift over one turn; inside of a drum around z
		float rr = std::sqrt(q.x * q.x + q.y * q.y); d = rr + r - s.h.x; if (d <= 0 || d > 0.7f) return false;
		float th = std::atan2(q.x, -q.y); if (th < 0) th += 6.2831853f; float z = s.h.z * (th / 6.2831853f - 0.5f); if (std::fabs(q.z - z) > s.h.y) return false;
		n = v3(-q.x / rr, -q.y / rr, 0); return true;
	}
	// a flight of h.x steps down along x
	float x = q.x - STAIR_X; if (x < 0 || std::fabs(q.z) > s.h.z) return false; int i = (int)(x / STAIR_W); if (i >= (int)s.h.x) return false; float top = stairTop(s, i), dy = top - q.y + r; if (dy <= 0) return false;
	float dx = (i + 1) * STAIR_W - x + r; if (dx < dy && q.y > stairTop(s, i + 1)) { d = dx; n = v3(1, 0, 0); } else { d = dy; n = v3(0, 1, 0); } return true;
}

static inline bool diskAgainst(V3 D, V3 axle, float r, float hw, bool inside, float deep, V3 x, Hit &o) {
	float dist = len(D); V3 n; if (inside) n = D; else { if (dist < 1e-6f) return false; n = D * (1 / dist); }
	float k = dot(n, axle), side = std::sqrt(std::max(0.0f, 1 - k * k)), lean = std::fabs(k); float sup = r * side + hw * lean * std::min(1.0f, 4 * lean);
	o.d = inside ? sup + deep : sup - dist; if (o.d <= 0) return false; o.n = n; V3 across = n - axle * k; if (side > 1e-3f) across = across * (1 / side); else across = v3(0, 0, 0);
	o.p = x - across * (r * std::min(1.0f, side)) - axle * (hw * (k > 0 ? 1.0f : -1.0f) * std::min(1.0f, 4 * lean)); return true;
}
static bool boxDisk(const M3 &R, V3 h, V3 c, V3 x, V3 axle, float r, float hw, Hit &o) {
	V3 l = tmul(R, x - c), q = v3(clampf(l.x, -h.x, h.x), clampf(l.y, -h.y, h.y), clampf(l.z, -h.z, h.z)); V3 D = l - q; float reach = r + hw; if (len2(D) > reach * reach) return false;
	if (len2(D) > 1e-10f) return diskAgainst(mul(R, D), axle, r, hw, false, 0, x, o);
	float dx = h.x - std::fabs(l.x), dy = h.y - std::fabs(l.y), dz = h.z - std::fabs(l.z); V3 n; float deep;
	if (dx <= dy && dx <= dz) { deep = dx; n = col(R, 0) * (l.x > 0 ? 1.0f : -1.0f); } else if (dy <= dz) { deep = dy; n = col(R, 1) * (l.y > 0 ? 1.0f : -1.0f); } else { deep = dz; n = col(R, 2) * (l.z > 0 ? 1.0f : -1.0f); }
	return diskAgainst(n, axle, r, hw, true, deep, x, o);
}
// A wheel (a short cylinder) against an obstacle.
bool wheelHit(const Shape &s, V3 c, V3 x, V3 axle, float r, float hw, Hit *out, int &count) {
	Hit o; bool any = false;
	if (s.type == Shape::BOX) { if (boxDisk(s.R, s.h, c, x, axle, r, hw, o)) { out[count++] = o; any = true; } }
	else if (s.type == Shape::CYL) {
		V3 l = tmul(s.R, x - c); float rr = std::sqrt(l.x * l.x + l.z * l.z), y = clampf(l.y, -s.h.y, s.h.y), k = rr > 1e-6f ? std::min(1.0f, s.h.x / rr) : 0; V3 D = l - v3(l.x * k, y, l.z * k);
		if (len2(D) > (r + hw) * (r + hw)) return false;
		if (len2(D) > 1e-10f) { if (diskAgainst(mul(s.R, D), axle, r, hw, false, 0, x, o)) { out[count++] = o; any = true; } }
		else if (diskAgainst(mul(s.R, v3(l.x / std::max(rr, 1e-6f), 0, l.z / std::max(rr, 1e-6f))), axle, r, hw, true, s.h.x - rr, x, o)) { out[count++] = o; any = true; }
	} else if (s.type == Shape::LOOP) {
		V3 q = x - c; float rr = std::sqrt(q.x * q.x + q.y * q.y); if (rr < s.h.x - r - hw || rr > s.h.x + 0.4f) return false; float th = std::atan2(q.x, -q.y); if (th < 0) th += 6.2831853f; float z = s.h.z * (th / 6.2831853f - 0.5f); if (std::fabs(q.z - z) > s.h.y) return false;
		V3 n = v3(-q.x / rr, -q.y / rr, 0); float dist = s.h.x - rr; if (dist > 1e-4f ? diskAgainst(n * dist, axle, r, hw, false, 0, x, o) : diskAgainst(n, axle, r, hw, true, -dist, x, o)) { out[count++] = o; any = true; }
	} else {
		V3 q = x - c; if (std::fabs(q.z) > s.h.z + hw) return false; int i0 = (int)std::floor((q.x - r - STAIR_X) / STAIR_W), i1 = (int)std::floor((q.x + r - STAIR_X) / STAIR_W); Hit best[2]; int nb = 0;
		for (int i = std::max(0, i0); i <= std::min((int)s.h.x - 1, i1); i++) { float top = stairTop(s, i); V3 bc = c + v3(STAIR_X + (i + 0.5f) * STAIR_W, top - 5.0f, 0); if (boxDisk(ident(), v3(STAIR_W * 0.5f, 5.0f, s.h.z), bc, x, axle, r, hw, o)) { if (nb < 2) best[nb++] = o; else if (o.d > std::min(best[0].d, best[1].d)) best[best[0].d < best[1].d ? 0 : 1] = o; } }
		for (int i = 0; i < nb; i++) if (count < 6) { out[count++] = best[i]; any = true; }
	}
	return any;
}

V3 surfaceVel(const Shape &s, V3 at) { V3 u = s.v + s.belt; if (len2(s.w) > 0) u += cross(s.w, at); if (s.kind == Shape::SLIDER) u += s.axis * s.speed; return u; }

// Which obstacles are within reach, and which nodes of the car could touch them soon.
void Car::nearby(World &W, float reach) {
	near.clear(); V3 a, b;
	if (soft) { a = v3(1e9f, 1e9f, 1e9f); b = -a; for (int i = 0; i < nn; i++) if (nodeOn[i]) { const N4 &p = X[i]; a = v3(std::min(a.x, p.x), std::min(a.y, p.y), std::min(a.z, p.z)); b = v3(std::max(b.x, p.x), std::max(b.y, p.y), std::max(b.z, p.z)); } }
	else { M3 R = mat(H.q); V3 m = (lo + hi) * 0.5f, h = (hi - lo) * 0.5f, c = H.x + mul(R, m); V3 e = v3(std::fabs(R.r[0].x) * h.x + std::fabs(R.r[0].y) * h.y + std::fabs(R.r[0].z) * h.z, std::fabs(R.r[1].x) * h.x + std::fabs(R.r[1].y) * h.y + std::fabs(R.r[1].z) * h.z, std::fabs(R.r[2].x) * h.x + std::fabs(R.r[2].y) * h.y + std::fabs(R.r[2].z) * h.z); a = c - e; b = c + e; }
	for (int k = 0; k < 4; k++) if (wh[k].on || soft) { V3 e = v3(wh[k].r, wh[k].r, wh[k].r), p = wh[k].b.x; a = v3(std::min(a.x, p.x - e.x), std::min(a.y, p.y - e.y), std::min(a.z, p.z - e.z)); b = v3(std::max(b.x, p.x + e.x), std::max(b.y, p.y + e.y), std::max(b.z, p.z + e.z)); }
	V3 mid = (a + b) * 0.5f, hf = (b - a) * 0.5f + v3(reach, reach, reach);
	size_t used = 0;
	for (int id = 0; id < (int)W.shapes.size(); id++) {
		Shape &s = W.shapes[id]; if (!s.on) continue; V3 c = s.c - O; bool in = true;
		if (s.type == Shape::BOX) {   // box against box, on the obstacle's axes
			V3 l = tmul(s.R, mid - c); for (int k = 0; k < 3 && in; k++) { V3 ax = col(s.R, k); float e = std::fabs(ax.x) * hf.x + std::fabs(ax.y) * hf.y + std::fabs(ax.z) * hf.z; if (std::fabs(comp(l, k)) > comp(s.h, k) + e) in = false; }
		} else if (s.type == Shape::CYL) { V3 l = tmul(s.R, mid - c); float e = len(hf); if (std::fabs(l.y) > s.h.y + e || l.x * l.x + l.z * l.z > (s.h.x + e) * (s.h.x + e)) in = false; }
		else if (s.type == Shape::LOOP) { V3 l = mid - c; float e = len(hf), rr = std::sqrt(l.x * l.x + l.y * l.y); if (rr > s.h.x + e + 0.6f || rr < s.h.x - e - 0.2f) in = false; }
		else in = b.x + reach + O.x > s.c.x + STAIR_X && a.x - reach + O.x < s.c.x + STAIR_X + s.h.x * STAIR_W;
		if (!in) continue;
		near.push_back({c, &s, id}); if (cand.size() <= used) cand.emplace_back(); cand[used].clear();
		if (soft) { V3 n; float d; for (int i = 0; i < nn; i++) if (nodeOn[i] && probe(s, c, xyz(X[i]), reach, n, d)) cand[used].push_back(i); }
		used++;
	}
}

static inline float bias(float d, float dt) { return std::min(std::max(0.0f, d - 0.003f) * 0.08f / dt, 1.5f); }     // how fast an overlap may open again

void Car::nodeShapes(World &W, float dt) {
	V3 sum = {0, 0, 0};
	for (size_t k = 0; k < near.size(); k++) {
		Shape &s = W.shapes[near[k].id]; if (!s.on) continue;
		V3 c = s.c - O, n; float d; V3 J = {0, 0, 0}; float work = 0; bool wall = tall(s);
		for (int i : cand[k]) {
			if (!nodeOn[i] || !probe(s, c, xyz(X[i]), 0.004f, n, d)) continue;
			V3 p = xyz(X[i]), u = surfaceVel(s, p - c), r = xyz(V[i]) - u; float vn = dot(r, n), want = bias(d, dt), m = mass[i];
			if (vn >= want) continue;
			float j = want - vn; V3 t = r - n * vn; float tl = len(t), fr = std::min(s.rub() * j, tl); V3 dv = n * j; if (tl > 1e-6f) dv -= t * (fr / tl);
			add(V[i], dv); J += dv * m; if (wall) push(dv * m, p); work += m * vn * vn * 0.5f;
		}
		if (len2(J) > 0) { feel(near[k].id, -J, work); sum += J; }
	}
	Jsum += sum;
}

// Engine block (a box) against the obstacles, eight corners, by impulses. gap: folded sheet between the two.
void Car::rigidShapes(World &W, Rigid &b, V3 half, float gap, float dt) {
	M3 R = mat(b.q);
	for (auto &nl : near) {
		Shape &s = W.shapes[nl.id]; if (!s.on) continue; V3 c = s.c - O;
		for (int k = 0; k < 8; k++) {
			V3 p = b.x + mul(R, v3(k & 1 ? half.x : -half.x, k & 2 ? half.y : -half.y, k & 4 ? half.z : -half.z)); V3 n; float d; if (!probe(s, c, p, gap, n, d)) continue;
			V3 r = p - b.x, u = b.at(p) - surfaceVel(s, p - c); float vn = dot(u, n) - bias(d, dt);
			if (vn < 0) { V3 rn = cross(r, n); float w = 1 / b.m + dot(rn, b.invI(rn)); float j = -vn / w; V3 t = u - n * dot(u, n); float tl = len(t); V3 J = n * j; if (tl > 1e-5f) J -= t * (std::min(s.rub() * j, tl / (w + 1e-9f) * 0.5f) / tl); b.kick(J, p); feel(nl.id, -J); Jsum += J; if (tall(s)) push(J, p); (J.y > 0 ? engLow : engTop) += std::fabs(J.y); }
		}
	}
}

// Sheet metal and frame against the engine block and the wheels.
void Car::bodiesNear(float dt) {   // candidates for the next steps
	V3 hv = frameV(); float far = 0.03f + 16 * dt * 14; (void)hv; engN.clear(); for (int k = 0; k < 4; k++) whN[k].clear();
	M3 R = mat(eng.q); V3 h = engHalf() + v3(far, far, far); float er = len(h), e2 = er * er, w2[4]; for (int k = 0; k < 4; k++) { float r = wh[k].r + far; w2[k] = r * r + wh[k].hw * wh[k].hw; }
	for (int i = 0; i < nn; i++) {
		if (!nodeOn[i]) continue;
		V3 p = xyz(X[i]);
		if (engOn && !inEng[i]) { V3 q = p - eng.x; if (len2(q) < e2) { V3 l = tmul(R, q); if (std::fabs(l.x) < h.x && std::fabs(l.y) < h.y && std::fabs(l.z) < h.z) engN.push_back(i); } }
		for (int k = 0; k < 4; k++) if (len2(p - wh[k].b.x) < w2[k]) whN[k].push_back(i);
	}
}
void Car::nodeBodies(World &W, float dt) {
	(void)W; const float ease = 1 - clampf(lull * 12, 0, 1);
	if (engOn && !engN.empty()) {
		M3 R = mat(eng.q); V3 h = engHalf(); V3 J = {0, 0, 0}, T_ = {0, 0, 0};
		for (int i : engN) {
			V3 q = xyz(X[i]) - eng.x, l = tmul(R, q); float dx = std::fabs(l.x) - h.x, dy = std::fabs(l.y) - h.y, dz = std::fabs(l.z) - h.z;
			if (dx >= 0 || dy >= 0 || dz >= 0) continue;
			V3 n; float d; if (dx >= dy && dx >= dz) { d = -dx; n = col(R, 0) * (l.x > 0 ? 1.0f : -1.0f); } else if (dy >= dz) { d = -dy; n = col(R, 1) * (l.y > 0 ? 1.0f : -1.0f); } else { d = -dz; n = col(R, 2) * (l.z > 0 ? 1.0f : -1.0f); }
			V3 u = xyz(V[i]) - eng.v - cross(eng.w, q); float vn = dot(u, n), want = bias(d, dt) * ease, m = mass[i], me = m * eng.m / (m + eng.m);
			if (vn >= want) continue;
			float j = want - vn; V3 t = u - n * vn; float tl = len(t), fr = std::min(0.3f * j, tl); V3 I = n * (j * me); if (tl > 1e-6f) I -= t * (fr * me / tl);
			add(V[i], I * (1 / m)); J -= I; T_ -= cross(q, I); (I.y < 0 ? engLow : engTop) += std::fabs(I.y);
		}
		eng.v += J * (1 / eng.m); eng.w += eng.invI(T_);
	}
	for (int k = 0; k < 4; k++) {
		if (whN[k].empty()) continue;
		Wheel &w = wh[k]; V3 a = col(mat(w.b.q), 2); float r = w.r - 0.025f - w.crushed, hw = w.hw - 0.01f, r2 = r * r + hw * hw; V3 J = {0, 0, 0}, T_ = {0, 0, 0};
		if (r < 0.05f || (!w.on && w.loose < 0.22f)) continue;      // on its way out it does not catch on what is left around it
		for (int i : whN[k]) {
			V3 q = xyz(X[i]) - w.b.x; if (len2(q) > r2) continue;
			float s = dot(q, a), ds = std::fabs(s) - hw; if (ds >= 0) continue;
			V3 rad = q - a * s; float rr = len(rad), dr = rr - r; if (dr >= 0) continue;
			V3 n; float d; if (dr >= ds) { d = -dr; n = rad * (1 / std::max(rr, 1e-5f)); } else { d = -ds; n = a * (s > 0 ? 1.0f : -1.0f); }
			float vn = dot(xyz(V[i]) - w.b.v, n), want = bias(d, dt) * ease, m = mass[i], me = m * w.b.m / (m + w.b.m);
			if (vn >= want) continue;
			V3 I = n * ((want - vn) * me); add(V[i], I * (1 / m)); J -= I; T_ -= cross(q, I);
		}
		w.b.v += J * (1 / w.b.m); w.shock = std::max(w.shock, len(J) / dt); w.squeeze += (w.b.v.x * 0 + len(J) / dt - w.squeeze) * 0.02f; w.b.w += w.b.invI(T_) * 0.5f;
	}
}

// Folded sheet does not pass through itself: pairs of nodes that came close.
void Car::pairs() {
	pairA.clear(); pairB.clear(); pairD.clear(); const float cell = 0.066f, far2 = cell * cell; fit(); M3 R = mat(fitQ); int any = 0; V3 a = {1e9f, 1e9f, 1e9f}, b = -a;
	for (int i = 0; i < nn; i++) {
		V3 p = xyz(X[i]); moved[i] = nodeOn[i] && (island[i] != 0 || len2(p - fitC - mul(R, M->pos[i])) > 0.0009f);
		if (moved[i]) { any++; a = v3(std::min(a.x, p.x), std::min(a.y, p.y), std::min(a.z, p.z)); b = v3(std::max(b.x, p.x), std::max(b.y, p.y), std::max(b.z, p.z)); }
	}
	if (!any) return;
	V3 mid = xyz(X[M->cabin.empty() ? 0 : M->cabin[0]]); V3 big = {6, 4, 4}; a = v3(std::max(a.x, mid.x - big.x), std::max(a.y, mid.y - big.y), std::max(a.z, mid.z - big.z)) - v3(cell, cell, cell); b = v3(std::min(b.x, mid.x + big.x), std::min(b.y, mid.y + big.y), std::min(b.z, mid.z + big.z)) + v3(cell, cell, cell);
	int nx = std::min(200, (int)((b.x - a.x) / cell) + 1), ny = std::min(130, (int)((b.y - a.y) / cell) + 1), nz = std::min(130, (int)((b.z - a.z) / cell) + 1); if (nx < 1 || ny < 1 || nz < 1) return;
	size_t N = (size_t)nx * ny * nz; cellHead.assign(N + 1, 0); cellNext.resize(nn); const float ic = 1 / cell; int kept = 0;
	for (int i = 0; i < nn; i++) { V3 p = (xyz(X[i]) - a) * ic; int x = (int)p.x, y = (int)p.y, z = (int)p.z; if (!nodeOn[i] || p.x < 0 || p.y < 0 || p.z < 0 || x >= nx || y >= ny || z >= nz) { cellNext[i] = -1; continue; } int h = (x * ny + y) * nz + z; cellNext[i] = h; cellHead[h + 1]++; kept++; }
	for (size_t h = 0; h < N; h++) cellHead[h + 1] += cellHead[h];
	cellX.resize(3 * (kept + 8)); cellId.resize(kept + 8); cellFill.assign(cellHead.begin(), cellHead.end() - 1); float *cx = cellX.data(), *cy = cx + kept + 8, *cz = cy + kept + 8; for (int k = kept; k < kept + 8; k++) cx[k] = cy[k] = cz[k] = 1e9f;
	for (int i = 0; i < nn; i++) if (cellNext[i] >= 0) { int k = cellFill[cellNext[i]]++; cx[k] = X[i].x; cy[k] = X[i].y; cz[k] = X[i].z; cellId[k] = i; }
	const __m128 lim = _mm_set1_ps(far2);
	for (int i = 0; i < nn; i++) {
		if (!moved[i] || cellNext[i] < 0) continue;
		int h = cellNext[i], z = h % nz, y = (h / nz) % ny, x = h / nz / ny; int z0 = std::max(0, z - 1), z1 = std::min(nz - 1, z + 1); __m128 px = _mm_set1_ps(X[i].x), py = _mm_set1_ps(X[i].y), pz = _mm_set1_ps(X[i].z);
		for (int dx = std::max(0, x - 1); dx <= std::min(nx - 1, x + 1); dx++) for (int dy = std::max(0, y - 1); dy <= std::min(ny - 1, y + 1); dy++) {
			int r = (dx * ny + dy) * nz, e = cellHead[r + z1 + 1];
			for (int k = cellHead[r + z0]; k < e; k += 4) {
				__m128 a_ = _mm_sub_ps(_mm_loadu_ps(cx + k), px), b_ = _mm_sub_ps(_mm_loadu_ps(cy + k), py), c_ = _mm_sub_ps(_mm_loadu_ps(cz + k), pz); int m = _mm_movemask_ps(_mm_cmplt_ps(_mm_add_ps(_mm_add_ps(_mm_mul_ps(a_, a_), _mm_mul_ps(b_, b_)), _mm_mul_ps(c_, c_)), lim));
				for (; m; m &= m - 1) {
					int q = k + __builtin_ctz(m); if (q >= e) break;
					int j = cellId[q]; if (j == i || (moved[j] && j < i)) continue;
					float d = std::min(T.skin, 0.8f * len(M->pos[i] - M->pos[j])); if (d < 0.02f) continue;
					pairA.push_back(i); pairB.push_back(j); pairD.push_back(d);
				}
			}
		}
	}
}
void Car::selfContact(float dt) {
	const float ease = 1 - clampf(lull * 12, 0, 1);      // folded metal pushes itself apart only while it is being folded
	for (size_t k = 0; k < pairA.size(); k++) {
		int i = pairA[k], j = pairB[k]; V3 d = xyz(X[j]) - xyz(X[i]); float l2 = len2(d), D = pairD[k]; if (l2 >= D * D || l2 < 1e-10f) continue;
		float l = std::sqrt(l2); V3 n = d * (1 / l); float wi = X[i].w, wj = X[j].w, vn = dot(xyz(V[j]) - xyz(V[i]), n), want = std::min((D - l) * 0.04f / dt, 1.0f) * ease;
		if (vn >= want) continue;
		V3 J = n * ((want - vn) / (wi + wj)); add(V[j], J * wj); add(V[i], J * -wi);
	}
}

// ---------------------------------------------------------------- wheels
void Car::anchorOf(int k, Anchor &A) {
	Wheel &w = wh[k];
	if (!soft) { A.c = H.x; A.v = H.v; A.w = H.w; A.R = mat(H.q); A.M = H.m; return; }
	const std::vector<int> &an = M->anchor[k]; V3 c = {0, 0, 0}, v = {0, 0, 0}; float mt = 0;
	for (int i : an) { c += xyz(X[i]) * mass[i]; v += xyz(V[i]) * mass[i]; mt += mass[i]; } c = c * (1 / mt); v = v * (1 / mt);
	M3 P = {{{0, 0, 0}, {0, 0, 0}, {0, 0, 0}}}; V3 L = {0, 0, 0}; float xx = 0, yy = 0, zz = 0, xy = 0, xz = 0, yz = 0;
	for (int i : an) { float m = mass[i]; V3 r = xyz(X[i]) - c, q = M->pos[i] - w.ac, p = r * m; P.r[0] += q * p.x; P.r[1] += q * p.y; P.r[2] += q * p.z; L += cross(r, xyz(V[i]) - v) * m; xx += m * (r.y * r.y + r.z * r.z); yy += m * (r.x * r.x + r.z * r.z); zz += m * (r.x * r.x + r.y * r.y); xy -= m * r.x * r.y; xz -= m * r.x * r.z; yz -= m * r.y * r.z; }
	extract(P, w.aq, w.press < 0 ? 14 : 2); w.press = 0; A.c = c; A.v = v; A.M = mt; A.R = mat(w.aq); float e = 0.02f * (xx + yy + zz) + 1e-3f; M3 I = {{{xx + e, xy, xz}, {xy, yy + e, yz}, {xz, yz, zz + e}}}; A.Iinv = inverse(I); A.w = mul(A.Iinv, L);
}
void Car::anchorForce(int k, const Anchor &A, V3 Fo, V3 at, V3 tq) {
	if (!soft) { H.f += Fo; H.t += tq + cross(at - H.x, Fo); return; }
	V3 a = Fo * (1 / A.M), al = mul(A.Iinv, tq + cross(at - A.c, Fo));
	for (int i : M->anchor[k]) add(F[i], (a + cross(al, xyz(X[i]) - A.c)) * mass[i]);
}

static inline float grip(float x) { return x < 1 ? x * (2 - x) : 1 - 0.20f * (1 - std::exp(-(x - 1) * 0.35f)); }

// The joints part. What the arms, the spring and the squeezed tyre had stored goes into the wheel: it leaves the car.
void Car::wheelOff(World &W, int k) {
	Wheel &w = wh[k]; if (!w.on) return; w.on = false; w.loose = 0; Rigid &b = w.b; M3 R = mat(soft ? fitQ : H.q); float side = w.off.z + (soft ? M->whC[k].z : 0) > 0 ? 1.0f : -1.0f; side = M->whC[k].z > 0 ? 1.0f : -1.0f;
	float hit = std::max(hitSpeed, len(b.v - frameV())), kick = std::min(3.0f + 0.22f * hit, 26.0f) * (0.75f + 0.5f * w.sturdy * w.sturdy); V3 out = col(R, 2) * side, up = {0, 1, 0};
	b.v += out * (kick * 0.8f) + up * (kick * (0.25f + 0.2f * (w.sturdy - 0.8f))); b.w += col(R, 0) * (side * kick * 0.5f) + col(mat(b.q), 2) * (dot(b.v, col(R, 0)) > 0 ? -kick : kick);
	say(W, EV_WHEEL, b.x, b.v, (float)k);
}

void Car::wheels(World &W, float dt) {
	float gmax = 0; (void)gmax;
	for (int k = 0; k < 4; k++) {
		Wheel &w = wh[k]; Rigid &b = w.b; b.f = v3(0, -W.gravity * b.m, 0); b.t = v3(0, 0, 0); M3 Rw = mat(b.q); V3 ax = col(Rw, 2);
		Anchor A; V3 seat, up; V3 want = ax;
		if (w.on) {
			anchorOf(k, A); up = col(A.R, 1); seat = A.c + mul(A.R, w.off + w.slack); V3 e = b.x - seat, ve = b.v - A.v - cross(A.w, b.x - A.c); V3 el = tmul(A.R, e), vl = tmul(A.R, ve); V3 f;
			// strut: spring, damper and stops
			w.travel = el.y; float fs = -w.k * el.y - w.rest - w.c * vl.y; if (el.y > 0.085f) fs -= (el.y - 0.085f) * w.k * 45 * (vl.y > 0 ? 1.0f : 0.3f); if (el.y < -0.10f) fs -= (el.y + 0.10f) * w.k * 12 * (vl.y < 0 ? 1.0f : 0.3f); f.y = -0.0f; float lim = w.rest * 20; if (std::fabs(fs) > lim) { float o = (std::fabs(fs) - lim) / (w.k * 45) * (fs < 0 ? 1.0f : -1.0f); w.slack.y += clampf(o, -25.0f * dt, 25.0f * dt); } fs = clampf(fs, -1.6f * lim, 1.6f * lim);
			// arms: stiff, bend beyond their strength
			float kh = std::min(3.0e6f, 0.10f * b.m / (dt * dt)), ch = 2 * 0.25f * std::sqrt(kh * b.m), S = M->strength; float fx = -kh * el.x - ch * vl.x, fz = -kh * el.z - ch * vl.z, mx = T.susX * S, mz = T.susZ * S;
			if (std::fabs(kh * el.x) > mx) { float o = (std::fabs(el.x) - mx / kh) * (el.x > 0 ? 1 : -1); w.slack.x += o; } if (std::fabs(kh * el.z) > mz) { float o = (std::fabs(el.z) - mz / kh) * (el.z > 0 ? 1 : -1); w.slack.z += o; }
			fx = clampf(fx, -1.4f * mx, 1.4f * mx); fz = clampf(fz, -1.4f * mz, 1.4f * mz); f = v3(fx, fs, fz); V3 Fw = mul(A.R, f); b.f += Fw;
			// the axle keeps its direction in the carrier
			Q st = rotv(v3(0, w.front ? -w.steer : 0, 0)); want = mul(A.R, mul(mat(mul(w.aim, st)), v3(0, 0, 1))); V3 er = cross(ax, want); if (dot(ax, want) < 0) er = norm(er + v3(1e-4f, 0, 0)); float It = b.I.x, kt = std::min(5.0e4f, 0.10f * It / (dt * dt)), ct = 2 * 0.35f * std::sqrt(kt * It); V3 wr = b.w - A.w; wr -= ax * dot(wr, ax); V3 tq = er * kt - wr * ct; float tl = len(er) * kt, mt = std::max(T.susT * S, 8.8f * w.rest * w.hw);
			{ float over = std::fabs(fs) * 0.14f - std::max(mt, 0.14f * 11 * w.rest); if (over > 0) { float side = w.off.z > 0 ? 1.0f : -1.0f; w.aim = norm(mul(rotv(v3(-side * std::min(over / mt, 3.0f) * 11.0f * dt * (fs < 0 ? 1.0f : -1.0f), 0, 0)), w.aim)); } }      // a hard landing spreads the wheels
			if (tl > mt) { V3 ax2 = norm(er); float o = (tl - mt) / kt; w.aim = norm(mul(rotv(tmul(A.R, ax2) * -o), w.aim)); } float t2 = len(tq); if (t2 > 1.5f * mt) tq = tq * (1.5f * mt / t2); b.t += tq;
			// engine and brakes turn the wheel against the car
			float spin = dot(b.w - A.w, ax), Tq = w.torque; float hold = std::fabs(spin) * w.spinI / dt * 0.8f; Tq += spin > 0 ? -std::min(w.brake, hold) : std::min(w.brake, hold); b.t += ax * Tq;
			anchorForce(k, A, -Fw, b.x, -tq - ax * (Tq * (w.torque != 0 && w.brake == 0 ? 0.35f : 1.0f)));
			float slack = std::sqrt(w.slack.x * w.slack.x + w.slack.z * w.slack.z + 0.45f * w.slack.y * w.slack.y), lean = 2 * std::acos(clampf(std::fabs(w.aim.w), 0, 1));
#ifdef WHEEL_TALK
			if (slack > T.susBreak * w.sturdy || len(el) > 0.40f || lean > 0.62f * w.sturdy || w.moved > T.susGone * w.sturdy * std::max(1.0f, w.r / 0.33f)) printf("WHEEL %d slack %.3f (%.3f %.3f %.3f) el %.3f lean %.3f moved %.3f load %.0f fs %.0f rest %.0f mt %.0f tl %.0f hw %.2f\n", k, slack, w.slack.x, w.slack.y, w.slack.z, len(el), lean, w.moved, w.load, fs, w.rest, mt, tl, w.hw);
#endif
			if (slack > T.susBreak * w.sturdy || len(el) > 0.40f || lean > 0.62f * w.sturdy || w.moved > T.susGone * w.sturdy * std::max(1.0f, w.r / 0.33f)) wheelOff(W, k);
			if (!w.flat && w.squeeze > 28e3f * M->strength) { w.flat = true; say(W, EV_TYRE, b.x, b.v, (float)k); } w.squeeze = 0;
		} else { float s = dot(b.w, ax); b.t -= ax * (s * 0.02f); w.loose += dt; float v = len(b.v); if (v > 1) b.f -= b.v * (0.12f * v); }
		// road and obstacles
		Hit hit[8]; int nh_ = 0, ids[8]; float r = w.r - (w.flat ? 0.055f : 0) - w.crushed; V3 a2 = ax;
		for (auto &nl : near) { Shape &s = W.shapes[nl.id]; if (!s.on || nh_ > 5) continue; int c0 = nh_; V3 c = s.c - O; wheelHit(s, c, b.x, a2, r, w.hw, hit, nh_); for (int j = c0; j < nh_; j++) { ids[j] = nl.id; hit[j].vs = surfaceVel(s, hit[j].p - c); hit[j].mu = s.mu; } }
		w.ground = false; w.load = 0; w.slip = 0; w.slipA = 0; w.sore -= dt; if (!nh_) w.fall = 0;
		for (int i = 0; i < nh_; i++) {
			Hit &h = hit[i]; bool dup = false; for (int j = 0; j < nh_; j++) if (j != i && dot(hit[j].n, h.n) > 0.96f && (hit[j].d > h.d || (hit[j].d == h.d && j < i))) dup = true; if (dup) continue;
			V3 vp = b.at(h.p) - h.vs; float vn = dot(vp, h.n), kt = std::min(w.kt, 0.12f * b.m / (dt * dt)), deep = w.r * 0.24f; float ct = 2 * 0.10f * std::sqrt(kt * b.m); float N = kt * std::min(h.d, deep) - ct * vn;
			if (w.on && vn < -5.5f && w.sore <= 0 && (h.d > deep || std::fabs(dot(h.n, ax)) > 0.55f)) {      // the rim itself strikes: the arms bend, and at a harder blow the hub breaks off
				float v = -vn, c = clampf((v - 5.5f) * 0.05f / w.sturdy, 0, 0.55f); w.sore = 0.08f; w.flat = w.flat || v > 7; if (v > 7) say(W, EV_TYRE, b.x, b.v, (float)k);
				if (v > 13.5f * w.sturdy) wheelOff(W, k); else { V3 l = tmul(mat(soft ? fitQ : H.q), h.n); float side = M->whC[k].z > 0 ? 1.0f : -1.0f; V3 t = std::fabs(l.y) > 0.6f ? v3(-side * c, 0.25f * side * c, 0) : v3(0, (l.x < 0 ? 1.0f : -1.0f) * side * c, 0); w.aim = norm(mul(rotv(t), w.aim)); w.slack += tmul(mat(soft ? w.aq : H.q), h.n) * (0.10f * c); }
			}
			if (h.d > deep) { float kr = std::min(3.0e6f, 0.12f * b.m / (dt * dt)); float add_ = kr * (h.d - deep) * (vn < 0 ? 1.0f : 0.3f) - 0.3f * std::sqrt(kr * b.m) * vn; N += add_; float cap = 80e3f * M->strength; if (N > cap) { if (w.crushed < 0.01f) w.dent = tmul(Rw, -h.n); if (vn > -3.0f && w.crushed > 0.015f) w.both = true; if (!w.flat && w.crushed > 0.02f) { w.flat = true; say(W, EV_TYRE, b.x, b.v, (float)k); } if (w.crushed < w.r * 0.45f) { w.crushed = std::min(w.r * 0.45f, w.crushed + (N - cap) / kr); N = cap; } else N = std::min(N, 9 * cap); } if (!w.flat && add_ > 68e3f * M->strength) { w.flat = true; say(W, EV_TYRE, b.x, b.v, (float)k); } }
			if (!w.on) { w.fall = std::max(w.fall, -vn); if (vn > 1.2f + 0.75f * w.fall) continue; }      // the tyre let go of its air: no catapult
			if (N <= 0) continue; V3 F_ = h.n * N; float lean = std::fabs(dot(h.n, ax));
			if (lean < 0.55f) {
				V3 fw = norm(cross(h.n, ax)), sd = cross(fw, h.n); float vf = dot(b.v - h.vs, fw), sx = dot(vp, fw), sy = dot(vp, sd), ref = std::max(std::fabs(vf), 3.0f); float cx = sx / ref, cy = sy / ref, sl = std::sqrt(cx * cx + cy * cy) + 1e-9f, mu = h.mu * set.mu * (w.flat ? 0.65f : 1.0f), g_ = grip(sl / 0.115f) * mu * N; float vs = std::sqrt(sx * sx + sy * sy), cap = vs * 0.45f / dt / (1 / b.m + w.r * w.r / w.spinI); g_ = std::min(g_, cap);
				F_ -= (fw * cx + sd * cy) * (g_ / sl); if (h.n.y > 0.5f || N > w.load) { w.ground = true; w.load = N; w.slip = cx; w.slipA = cy; w.at = h.p; w.surf = ids[i]; } float roll = 0.012f * N * r; float sp = dot(b.w, ax); b.t -= ax * (sp > 0 ? std::min(roll, sp * w.spinI / dt * 0.5f) : -std::min(roll, -sp * w.spinI / dt * 0.5f));
			} else { V3 t = vp - h.n * vn; float tl = len(t); if (tl > 1e-5f) F_ -= t * (std::min(0.6f * h.mu * N, tl * 0.3f * b.m / dt) / tl); }
			b.force(F_, h.p); feel(ids[i], F_ * -dt); if (h.n.y < 0.7f) Jsum += F_ * dt; if (w.on && h.n.y < 0.3f && tall(W.shapes[ids[i]])) push(F_ * dt, h.p);
		}
		b.step(dt); w.turn += dot(b.w - (w.on ? A.w : v3(0, 0, 0)), ax) * dt;
		if (!okv(b.x) || !okv(b.v)) { b.x = w.on ? seat : H.x; b.v = v3(0, 0, 0); b.w = v3(0, 0, 0); b.q = qid(); }
	}
}
}   // namespace crash
