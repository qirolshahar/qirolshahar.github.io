// Sheet metal, frame, and how they yield and break.
#include "crash.h"
#include "crew.h"
#include <chrono>
#include <cstdlib>
#include <immintrin.h>
#include <map>

namespace crash {
Tune T;
Tune::Tune() {
	//                        k       fc      ft      eb    hard  pack
	beam[B_RAIL]     = {1.4e7f, 75e3f, 160e3f, 0.30f, 0.6f, 0.34f};
	beam[B_CRASHBOX] = {1.0e7f, 48e3f, 110e3f, 0.30f, 0.4f, 0.30f};
	beam[B_FRAME]    = {1.8e7f, 95e3f, 150e3f, 0.24f, 0.8f, 0.40f};
	beam[B_PILLAR]   = {1.4e7f, 60e3f, 78e3f,  0.10f, 0.5f, 0.40f};
	beam[B_LIGHT]    = {8.0e6f, 24e3f, 60e3f,  0.28f, 0.5f, 0.30f};
	beam[B_WELD]     = {4.0e6f, 9e3f,  13e3f,  0.55f, 0.3f, 0.35f};
	beam[B_HINGE]    = {5.0e6f, 24e3f, 26e3f,  0.35f, 0.3f, 0.40f};
	beam[B_LATCH]    = {5.0e6f, 16e3f, 17e3f,  0.25f, 0.2f, 0.40f};
	beam[B_CLIP]     = {1.5e6f, 2.6e3f, 2.6e3f, 0.30f, 0.0f, 0.35f};
	beam[B_SEAM]     = {4.0e6f, 7e3f,  7e3f,   0.020f, 0.0f, 0.0f};    // coincident nodes: break after 20 mm
	beam[B_BOND]     = {2.0e6f, 5e3f,  5e3f,   0.015f, 0.0f, 0.0f};
	//                     k        m       soft
	rod[B_RAIL]     = {1.6e5f, 5.2e3f, 0.42f};
	rod[B_CRASHBOX] = {1.0e5f, 3.0e3f, 0.40f};
	rod[B_FRAME]    = {2.2e5f, 16.0e3f, 0.45f};
	rod[B_PILLAR]   = {1.4e5f, 4.2e3f, 0.45f};
	rod[B_LIGHT]    = {4.0e4f, 1.1e3f, 0.50f};
	for (int i = B_WELD; i < B_TYPES; i++) rod[i] = {0, 0, 1};
	SheetLaw steel = {5.0e6f, 9.0e3f, 0.26f, 60.0f, 9.0f};
	for (int i = 0; i < G_COUNT; i++) sheet[i] = steel;
	sheet[G_FRONT] = sheet[G_REAR] = {2.2e6f, 4.0e3f, 0.16f, 30.0f, 5.0f};
	sheet[G_BONNET] = sheet[G_BOOT] = {5.0e6f, 8.0e3f, 0.24f, 160.0f, 22.0f};
	sheet[G_DOOR_L] = sheet[G_DOOR_R] = {5.0e6f, 9.0e3f, 0.24f, 220.0f, 34.0f};
	sheet[G_WING_L] = sheet[G_WING_R] = {4.0e6f, 6.5e3f, 0.22f, 40.0f, 6.0f};
	sheet[G_ROOF] = {5.0e6f, 9.0e3f, 0.22f, 80.0f, 12.0f};
	SheetLaw pane = {5.0e6f, 6.0e3f, 0.012f, 260.0f, 40.0f};
	sheet[G_GLASS_L] = sheet[G_GLASS_R] = sheet[G_SIDEGLASS] = sheet[G_BACKLIGHT] = pane;
	sheet[G_SCREEN] = {5.0e6f, 5.0e3f, 0.09f, 200.0f, 26.0f};
	sheet[G_SPOILER] = {3.0e6f, 5.0e3f, 0.10f, 200.0f, 30.0f};
	// matched to the finite-element runs of the 350Z into a wall at 64, 100 and 270 km/h
	for (int i = 0; i < B_TYPES; i++) { float q = i == B_PILLAR ? 0.95f : 0.7f; beam[i].fc *= q; beam[i].ft *= q; rod[i].m *= q; }
	for (auto &q : sheet) q.fy *= 0.7f;
}

bool Model::load(const float *f, int nf, const int *i, int ni) {
	if (ni < 16 || nf < 64) return false;
	id = i[0]; nn = i[1]; ns = i[2]; nt = i[3]; int nb = i[4], nrod = i[5], nc = i[6], nm = i[7], na[4] = {i[8], i[9], i[10], i[11]};
	int k = 16, q = 64;
	if (ni < k + 4 * nt + 3 * nb + 4 * nrod + nc + nm + na[0] + na[1] + na[2] + na[3] || nf < q + 4 * nn + nb + nrod) return false;
	mass = f[0]; length = f[1]; roof = f[2]; width = f[3]; strength = f[4];
	engC = v3(f[5], f[6], f[7]); engH = v3(f[8], f[9], f[10]); engM = f[11];
	for (int w = 0; w < 4; w++) { const float *g = f + 12 + 6 * w; whC[w] = v3(g[0], g[1], g[2]); whR[w] = g[3]; whW[w] = g[4]; whM[w] = g[5]; }
	pos.resize(nn); m.resize(nn);
	for (int n = 0; n < nn; n++, q += 4) { pos[n] = v3(f[q], f[q + 1], f[q + 2]); m[n] = f[q + 3]; }
	tri.resize(3 * nt); grp.resize(nt);
	for (int n = 0; n < nt; n++, k += 4) { for (int j = 0; j < 3; j++) { tri[3 * n + j] = i[k + j]; if (i[k + j] < 0 || i[k + j] >= nn) return false; } grp[n] = (uint8_t)i[k + 3]; }
	beams.resize(nb); for (int n = 0; n < nb; n++, k += 3) { beams[n] = {i[k], i[k + 1], (uint8_t)i[k + 2], f[q++]}; if (i[k] < 0 || i[k] >= nn || i[k + 1] < 0 || i[k + 1] >= nn || i[k + 2] >= B_TYPES) return false; }
	rods.resize(nrod); for (int n = 0; n < nrod; n++, k += 4) rods[n] = {i[k], i[k + 1], i[k + 2], (uint8_t)i[k + 3], f[q++]};
	cabin.assign(i + k, i + k + nc); k += nc; mounts.assign(i + k, i + k + nm); k += nm;
	for (int w = 0; w < 4; w++) { anchor[w].assign(i + k, i + k + na[w]); k += na[w]; }
	return true;
}

static inline float share(float ma, float mb, int da, int db) { return std::min(ma / da, mb / db); }

float angleOf(float s, float c);
void Car::build(const Model &m, D3 at, float yaw, float vx) {
	M = &m; nn = m.nn; ns = m.ns; O = at; seatC = v3(0, 0, 0);
	X.assign(nn, {0, 0, 0, 0}); V = X; F = X; mass = m.m; if (payload > 0 && !m.cabin.empty()) for (int i : m.cabin) mass[i] += payload / m.cabin.size(); nodeOn.assign(nn, 1); island.assign(nn, 0); moved.assign(nn, 0);
	for (int i = 0; i < nn; i++) X[i] = {m.pos[i].x, m.pos[i].y, m.pos[i].z, 1.0f / mass[i]};
	// sheet edges and their hinges
	std::map<std::pair<int, int>, std::vector<int>> E;
	for (int t = 0; t < m.nt; t++) for (int j = 0; j < 3; j++) { int a = m.tri[3 * t + j], b = m.tri[3 * t + (j + 1) % 3]; E[{std::min(a, b), std::max(a, b)}].push_back(t); }
	std::vector<int> deg(nn, 0); triE.assign(3 * m.nt, -1); triOn.assign(m.nt, 1);
	auto addEdge = [&](int a, int b, float k, float fc, float ft, float br, float hard, float pack, uint8_t type, uint8_t grp) {
		eT.push_back(-1); eT.push_back(-1);
		ea.push_back(a); eb.push_back(b); float L = len(m.pos[a] - m.pos[b]); eL.push_back(L); e0.push_back(L); ek.push_back(k); ec.push_back(0); efc.push_back(fc); eft.push_back(ft);
		ebr.push_back(br); eh.push_back(hard); epk.push_back(pack); ew.push_back(0); eOn.push_back(1); eType.push_back(type); eGrp.push_back(grp); deg[a]++; deg[b]++; return ne++;
	};
	ne = nh = nr = 0; ea.clear(); eb.clear(); eL.clear(); e0.clear(); ek.clear(); ec.clear(); efc.clear(); eft.clear(); ebr.clear(); eh.clear(); epk.clear(); ew.clear(); eOn.clear(); eType.clear(); eGrp.clear(); eT.clear(); hT.clear();
	ha.clear(); hb.clear(); hc.clear(); hd.clear(); hEdge.clear(); h0.clear(); hk.clear(); hm.clear(); hA.clear(); hOn.clear();
	ra.clear(); rb.clear(); rc.clear(); r0.clear(); rk.clear(); rm.clear(); rs.clear(); rw.clear(); rOn.clear(); rType.clear();
	float S = m.strength;
	for (auto &e : E) {
		int a = e.first.first, b = e.first.second; int g = m.grp[e.second[0]]; if (e.second.size() > 1 && m.grp[e.second[1]] == G_SHELL) g = G_SHELL;
		const SheetLaw &q = T.sheet[g]; float L = len(m.pos[a] - m.pos[b]); 
		float eb_ = q.eb; if (g == G_SHELL && std::min(m.pos[a].y, m.pos[b].y) > 0.66f * m.roof) eb_ = 0.13f;      // posts of the glass house: thin and full of welds
		float under = g == G_SHELL && std::max(m.pos[a].y, m.pos[b].y) < 0.20f * m.roof ? T.floor : 1.0f;                // the floor pan between its stiffeners folds easily
		int id = addEdge(a, b, q.k, q.fy * S * T.crumple * under, q.fy * S * under, eb_, 0.5f, 0.25f, 255, (uint8_t)g);
		for (int t : e.second) for (int j = 0; j < 3; j++) { int p = m.tri[3 * t + j], r = m.tri[3 * t + (j + 1) % 3]; if (std::min(p, r) == a && std::max(p, r) == b) triE[3 * t + j] = id; }
		eT[2 * id] = e.second[0]; if (e.second.size() > 1) eT[2 * id + 1] = e.second[1];
		if (e.second.size() == 2) {
			int t1 = e.second[0], t2 = e.second[1], c = -1, d = -1;
			for (int j = 0; j < 3; j++) { int p = m.tri[3 * t1 + j]; if (p != a && p != b) c = p; p = m.tri[3 * t2 + j]; if (p != a && p != b) d = p; }
			if (c < 0 || d < 0 || c == d) continue;
			// orientation so that t1 runs a,b,c
			bool fwd = false; for (int j = 0; j < 3; j++) if (m.tri[3 * t1 + j] == a && m.tri[3 * t1 + (j + 1) % 3] == b) fwd = true;
			ha.push_back(fwd ? a : b); hb.push_back(fwd ? b : a); hc.push_back(c); hd.push_back(d); hEdge.push_back(id); hT.push_back(t1); hT.push_back(t2); h0.push_back(0); hk.push_back(q.kb * S); hm.push_back(q.my * S); hOn.push_back(1);
			float A1 = len(cross(m.pos[b] - m.pos[a], m.pos[c] - m.pos[a])), A2 = len(cross(m.pos[b] - m.pos[a], m.pos[d] - m.pos[a])), hh = std::min(A1, A2) / std::max(L, 1e-4f), ml = std::min(std::min(mass[a], mass[b]), std::min(mass[c], mass[d]));
			hA.push_back(0.55f * std::min(A1, A2)); hk.back() = std::min(hk.back(), 0.030f * ml * hh * hh / (T.dt * T.dt * T.fold * T.fold)); nh++;
		}
	}
	for (const Beam &b : m.beams) { const BeamLaw &q = T.beam[b.type]; addEdge(b.a, b.b, q.k * b.scale, q.fc * S * b.scale, q.ft * S * b.scale, q.eb, q.hard, q.pack, b.type, 0); }
	for (int e = 0; e < ne; e++) {
		float q = share(mass[ea[e]], mass[eb[e]], deg[ea[e]], deg[eb[e]]); ek[e] = std::min(ek[e], T.stiff * q / (T.dt * T.dt));
		float mu = mass[ea[e]] * mass[eb[e]] / (mass[ea[e]] + mass[eb[e]]); ec[e] = std::min(2 * T.damp * std::sqrt(ek[e] * mu), 0.30f * q / T.dt);
	}
	for (const Rod &r : m.rods) {
		const RodLaw &q = T.rod[r.type]; if (q.k <= 0) continue; V3 p = m.pos[r.b] - m.pos[r.a], s = m.pos[r.c] - m.pos[r.b]; float lp = len(p), ls = len(s); if (lp < 0.02f || ls < 0.02f) continue;
		ra.push_back(r.a); rb.push_back(r.b); rc.push_back(r.c); { float co = clampf(dot(p, s) / (lp * ls), -1, 1); r0.push_back(angleOf(std::sqrt(std::max(0.0f, 1 - co * co)), co)); }
		float l = std::min(lp, ls), mm = std::min(mass[r.a], std::min(mass[r.b], mass[r.c])); rk.push_back(std::min(q.k * S * r.scale, 0.05f * mm * l * l / (T.dt * T.dt))); rm.push_back(q.m * S * r.scale); rs.push_back(q.soft); rw.push_back(0); rOn.push_back(1); rType.push_back(r.type); nr++;
	}
	rwp.assign(nr, 0); rq.assign(nr, 0);
	{   // the roof with its rails: what comes off when the posts tear
		top.assign(nn, 0); posts = postsTorn = 0; roofOff = false; float y0 = 1e9f, x0 = 1e9f, x1 = -1e9f; for (int t = 0; t < m.nt; t++) if (m.grp[t] == G_ROOF) for (int j = 0; j < 3; j++) { int i = m.tri[3 * t + j]; top[i] = 1; y0 = std::min(y0, m.pos[i].y); x0 = std::min(x0, m.pos[i].x); x1 = std::max(x1, m.pos[i].x); }
		if (y0 < 1e8f) { y0 = std::max(y0, 0.80f * m.roof); for (const Beam &e : m.beams) if (e.type == B_PILLAR || e.type == B_LIGHT) for (int i : {e.a, e.b}) if (i >= ns && m.pos[i].y > y0 - 0.02f && m.pos[i].x > x0 - 0.08f && m.pos[i].x < x1 + 0.08f) top[i] = 1; }
		for (const Beam &e : m.beams) if (e.type == B_PILLAR && top[e.a] != top[e.b]) posts++;
	}
	// pad the vector loops to whole blocks of four
	while (ne % 8) { ea.push_back(0); eb.push_back(nn > 1 ? 1 : 0); for (auto *v : {&eL, &e0, &ek, &ec, &efc, &eft, &ebr, &eh, &epk, &ew}) v->push_back(v == &eL || v == &e0 ? 1.0f : 0.0f); eOn.push_back(0); eT.push_back(-1); eT.push_back(-1); eType.push_back(254); eGrp.push_back(0); ne++; }
	while (nr % 4) { ra.push_back(0); rb.push_back(1); rc.push_back(2); r0.push_back(0); rk.push_back(1); rm.push_back(0); rs.push_back(1); rw.push_back(0); rOn.push_back(0); rType.push_back(B_FRAME); nr++; }
	while (nh % 4) { ha.push_back(0); hb.push_back(1); hc.push_back(2); hd.push_back(3); hEdge.push_back(-1); hT.push_back(-1); hT.push_back(-1); h0.push_back(0); hk.push_back(0); hm.push_back(0); hA.push_back(1); hOn.push_back(0); nh++; }
	ei.resize(ne); for (int e = 0; e < ne; e++) ei[e] = 1 / std::max(e0[e], 1e-3f);
	tmp.assign(nn, 0);
	// rest angles by one pass with everything at rest
	for (int i = 0; i < nh; i++) if (hOn[i]) {
		V3 a = xyz(X[ha[i]]), b = xyz(X[hb[i]]), c = xyz(X[hc[i]]), d = xyz(X[hd[i]]); V3 n1 = norm(cross(b - a, c - a)), n2 = norm(cross(d - a, b - a)); h0[i] = std::atan2(dot(cross(n1, n2), norm(b - a)), dot(n1, n2));
	}
	h0r = h0; nq.assign(nn, qid());
	// panes of glass: joined triangles of one glass group
	pane.assign(m.nt, -1); paneHurt.clear(); paneOn.clear();
	for (int t = 0; t < m.nt; t++) { int g = m.grp[t]; bool gl = g == G_GLASS_L || g == G_GLASS_R || g == G_SIDEGLASS || g == G_BACKLIGHT || g == G_SCREEN; if (!gl || pane[t] >= 0) continue;
		int id = (int)paneOn.size(); paneOn.push_back(1); paneHurt.push_back(0); std::vector<int> st = {t}; pane[t] = id; while (!st.empty()) { int s = st.back(); st.pop_back(); for (int j = 0; j < 3; j++) { int e = triE[3 * s + j]; if (e < 0) continue; int o = eT[2 * e] == s ? eT[2 * e + 1] : eT[2 * e]; if (o >= 0 && pane[o] < 0 && m.grp[o] == g) { pane[o] = id; st.push_back(o); } } } }
	// hull, engine, wheels
	loc.resize(nn); Q q0 = rotv(v3(0, yaw, 0)); H.q = q0; H.x = v3(0, 0, 0);
	eng.m = m.engM; eng.x = m.engC; V3 h = m.engH; eng.I = v3(h.y * h.y + h.z * h.z, h.x * h.x + h.z * h.z, h.x * h.x + h.y * h.y) * (m.engM / 3.0f); engOn = m.engM > 1;
	mountE.clear(); mountOn.assign(m.mounts.size(), 1); mountO.assign(m.mounts.size(), v3(0, 0, 0)); for (int n : m.mounts) mountE.push_back(m.pos[n] - m.engC);
	for (int i = 0; i < nn; i++) loc[i] = m.pos[i];
	hullInertia();
	for (int k = 0; k < 4; k++) {
		Wheel &w = wh[k]; w = Wheel(); w.r = m.whR[k]; w.hw = m.whW[k]; w.b.m = m.whM[k]; w.b.x = m.whC[k]; w.b.I = v3(0.30f, 0.30f, 0.55f) * (w.b.m * w.r * w.r); w.spinI = w.b.I.z; w.off = w.b.x - v3(H.x.x, H.x.y, H.x.z);
	}
	// from the car frame to the world
	V3 c0 = H.x; M3 R = mat(q0);
	auto place = [&](V3 p) { return mul(R, p); };
	eng.x = place(eng.x); eng.q = q0; for (int k = 0; k < 4; k++) { wh[k].b.x = place(wh[k].b.x); wh[k].b.q = q0; }
	H.x = place(c0); H.q = q0; H.v = mul(R, v3(vx, 0, 0)); H.w = v3(0, 0, 0); eng.v = H.v; for (int k = 0; k < 4; k++) { wh[k].b.v = H.v; wh[k].b.w = mul(R, v3(0, 0, -vx / wh[k].r)); }
	{   // springs: about 1.4 Hz front and 1.5 Hz rear
		float xf = 0.5f * (m.whC[0].x + m.whC[1].x), xr = 0.5f * (m.whC[2].x + m.whC[3].x), mf = H.m * (c0.x - xr) / std::max(0.5f, xf - xr); mf = clampf(mf, 0.25f * H.m, 0.75f * H.m); float mr = H.m - mf;
		for (int k = 0; k < 4; k++) { Wheel &w = wh[k]; float q = 0.5f * (k < 2 ? mf : mr), om = k < 2 ? 9.6f : 10.2f; w.front = k < 2; w.sturdy = 0.84f + 0.08f * (float)((m.id * 7 + k * 3 + seed) % 5); w.rest = q * 9.80665f; w.k = q * om * om; w.c = 2 * 0.42f * q * om; w.kt = 2.2e5f * std::max(1.0f, H.m / 1500.0f); w.aq = q0; V3 a = v3(0, 0, 0); float s = 0; for (int i : m.anchor[k]) { a += m.pos[i] * mass[i]; s += mass[i]; } w.ac = a * (1 / std::max(s, 1e-6f)); }
	}
	soft = false; vPrev = H.v; fitQ = q0; R0 = 0; for (V3 p : loc) R0 = std::max(R0, len(p)); R0 += 0.5f;
	cabRest = v3(0, 0, 0); cabM = 0; for (int i : m.cabin) { cabRest += m.pos[i] * mass[i]; cabM += mass[i]; } cabRest = cabRest * (1.0f / std::max(cabM, 1e-6f));
}

// Mass centre and inertia of everything but the wheels; loc[] become offsets from it, in the hull's own axes.
void Car::hullInertia() {
	M3 R = mat(H.q); V3 c = {0, 0, 0}; float mt = 0;
	bool first = stepNo == 0 && !soft; (void)first;
	for (int i = 0; i < nn; i++) if (island[i] == 0) { c += loc[i] * mass[i]; mt += mass[i]; }
	V3 el = tmul(R, eng.x - H.x); if (engOn) { c += el * eng.m; mt += eng.m; }
	c = c * (1.0f / mt); engL = el - c; if (engQ.w != 9) engQ = norm(mul(conj(H.q), eng.q)); float xx = 0, yy = 0, zz = 0;
	for (int i = 0; i < nn; i++) { loc[i] -= c; if (island[i] == 0) { V3 p = loc[i]; xx += mass[i] * (p.y * p.y + p.z * p.z); yy += mass[i] * (p.x * p.x + p.z * p.z); zz += mass[i] * (p.x * p.x + p.y * p.y); } }
	if (engOn) { V3 p = el - c; xx += eng.m * (p.y * p.y + p.z * p.z) + eng.I.x; yy += eng.m * (p.x * p.x + p.z * p.z) + eng.I.y; zz += eng.m * (p.x * p.x + p.y * p.y) + eng.I.z; }
	seatC -= c; V3 dx = mul(R, c); H.v += cross(H.w, dx); H.x += dx; H.m = mt; H.I = v3(xx, yy, zz);
	lo = v3(1e9f, 1e9f, 1e9f); hi = -lo; for (int i = 0; i < nn; i++) if (island[i] == 0) { V3 p = loc[i]; lo = v3(std::min(lo.x, p.x), std::min(lo.y, p.y), std::min(lo.z, p.z)); hi = v3(std::max(hi.x, p.x), std::max(hi.y, p.y), std::max(hi.z, p.z)); }
}

void Car::rebase() {   // keep local numbers small, floats are only exact near the origin
	V3 s = {std::floor(H.x.x + 0.5f), std::floor(H.x.y + 0.5f), std::floor(H.x.z + 0.5f)}; if (len2(s) < 16) return;
	O = O + s; for (int i = 0; i < nn; i++) add(X[i], -s); eng.x -= s; H.x -= s; fitC -= s; for (int k = 0; k < 4; k++) wh[k].b.x -= s;
}

void Car::melt() {
	if (soft) return; soft = true; calm = lull = 0; softTime = 0; still = 0; shape0.clear(); M3 R = mat(H.q);
	for (int i = 0; i < nn; i++) if (island[i] == 0) { V3 r = mul(R, loc[i]); put(X[i], H.x + r); put(V[i], H.v + cross(H.w, r)); }
	if (engOn) { V3 r = mul(R, engL); eng.x = H.x + r; if (engQ.w != 9) eng.q = norm(mul(H.q, engQ)); eng.v = H.v + cross(H.w, r); eng.w = H.w; }
	// the seats of the wheels move from the hull to the frame nodes that carry them
	for (int k = 0; k < 4; k++) if (wh[k].on) {
		V3 seat = H.x + mul(R, wh[k].off); Q aim = mul(H.q, wh[k].aim); Anchor A; wh[k].press = -1; wh[k].aq = H.q; anchorOf(k, A); wh[k].off = tmul(A.R, seat - A.c); wh[k].aim = norm(mul(conj(quat(A.R)), aim));
	}
}

void Car::freeze() {
	if (!soft) return;
	Anchor A[4]; for (int k = 0; k < 4; k++) if (wh[k].on) anchorOf(k, A[k]);
	V3 seat[4]; Q aim[4]; for (int k = 0; k < 4; k++) if (wh[k].on) { seat[k] = A[k].c + mul(A[k].R, wh[k].off + wh[k].slack); aim[k] = norm(mul(quat(A[k].R), wh[k].aim)); wh[k].slack = v3(0, 0, 0); }
	fit(); V3 c = {0, 0, 0}, p = {0, 0, 0}; float mt = 0;
	for (int i = 0; i < nn; i++) if (island[i] == 0) { c += xyz(X[i]) * mass[i]; p += xyz(V[i]) * mass[i]; mt += mass[i]; }
	if (engOn) { c += eng.x * eng.m; p += eng.v * eng.m; mt += eng.m; }
	c = c * (1 / mt); V3 v = p * (1 / mt); V3 L = {0, 0, 0}; float xx = 0, yy = 0, zz = 0, xy = 0, xz = 0, yz = 0;
	auto part = [&](V3 x, V3 u, float m) { V3 r = x - c; L += cross(r, u - v) * m; xx += m * (r.y * r.y + r.z * r.z); yy += m * (r.x * r.x + r.z * r.z); zz += m * (r.x * r.x + r.y * r.y); xy -= m * r.x * r.y; xz -= m * r.x * r.z; yz -= m * r.y * r.z; };
	for (int i = 0; i < nn; i++) if (island[i] == 0) part(xyz(X[i]), xyz(V[i]), mass[i]);
	if (engOn) part(eng.x, eng.v, eng.m);
	M3 I = {{{xx, xy, xz}, {xy, yy, yz}, {xz, yz, zz}}}; H.x = c; H.v = v; H.w = mul(inverse(I), L); H.q = fitQ; M3 R = mat(H.q);
	for (int i = 0; i < nn; i++) if (island[i] == 0) loc[i] = tmul(R, xyz(X[i]) - H.x);
	seatC = tmul(R, fitC - H.x); for (int i = 0; i < nn; i++) if (island[i]) V[i] = {0, 0, 0, 0};
	soft = false; hullInertia();
	for (int k = 0; k < 4; k++) if (wh[k].on) { wh[k].off = tmul(R, seat[k] - H.x); wh[k].aim = norm(mul(conj(H.q), aim[k])); }
}

void Car::fit() {   // rigid motion of the passenger cell
	V3 c = {0, 0, 0}; float mt = 0; for (int i : M->cabin) if (island[i] == 0) { c += xyz(X[i]) * mass[i]; mt += mass[i]; }
	if (mt < 1) return; c = c * (1 / mt); V3 rc = {0, 0, 0}; for (int i : M->cabin) if (island[i] == 0) rc += M->pos[i] * mass[i]; rc = rc * (1 / mt);
	M3 A = {{{0, 0, 0}, {0, 0, 0}, {0, 0, 0}}}; for (int i : M->cabin) if (island[i] == 0) { V3 p = (xyz(X[i]) - c) * mass[i], q = M->pos[i] - rc; A.r[0] += q * p.x; A.r[1] += q * p.y; A.r[2] += q * p.z; }
	extract(A, fitQ, 12); fitC = c - mul(mat(fitQ), rc);        // where the car frame's origin is now
}
V3 Car::frameV() const {
	if (!soft) return H.v; V3 p = {0, 0, 0}; float mt = 0; for (int i : M->cabin) if (island[i] == 0) { p += xyz(V[i]) * mass[i]; mt += mass[i]; } return mt > 0 ? p * (1 / mt) : H.v;
}

// ---------------------------------------------------------------- forces
static inline __m128 vabs(__m128 a) { return _mm_and_ps(a, _mm_castsi128_ps(_mm_set1_epi32(0x7fffffff))); }
static inline __m128 vclamp(__m128 x, __m128 a, __m128 b) { return _mm_min_ps(_mm_max_ps(x, a), b); }
static inline __m128 rsqrt(__m128 a) { __m128 r = _mm_rsqrt_ps(a); return _mm_mul_ps(_mm_mul_ps(_mm_set1_ps(0.5f), r), _mm_sub_ps(_mm_set1_ps(3.0f), _mm_mul_ps(_mm_mul_ps(a, r), r))); }

void Car::edges(int from, int to, N4 *f, float &flowed) {
	N4 *x = X.data(), *v = V.data(); const __m128 one = _mm_set1_ps(1.0f), eps = _mm_set1_ps(1e-10f), zero = _mm_setzero_ps();
	__m128 flow = zero;
	for (int e = from; e < to; e += 4) {
		if (!(*(uint32_t *)&eOn[e])) continue;
		const int *A = &ea[e], *B = &eb[e];
		__m128 d0 = _mm_sub_ps(_mm_load_ps(&x[B[0]].x), _mm_load_ps(&x[A[0]].x)), d1 = _mm_sub_ps(_mm_load_ps(&x[B[1]].x), _mm_load_ps(&x[A[1]].x)), d2 = _mm_sub_ps(_mm_load_ps(&x[B[2]].x), _mm_load_ps(&x[A[2]].x)), d3 = _mm_sub_ps(_mm_load_ps(&x[B[3]].x), _mm_load_ps(&x[A[3]].x));
		_MM_TRANSPOSE4_PS(d0, d1, d2, d3);
		__m128 l2 = _mm_add_ps(_mm_add_ps(_mm_mul_ps(d0, d0), _mm_mul_ps(d1, d1)), _mm_add_ps(_mm_mul_ps(d2, d2), eps)), il = rsqrt(l2), l = _mm_mul_ps(l2, il);
		__m128 L = _mm_loadu_ps(&eL[e]), L0 = _mm_loadu_ps(&e0[e]), k = _mm_loadu_ps(&ek[e]);
		__m128 fe = _mm_mul_ps(k, _mm_sub_ps(l, L));
		__m128 w = _mm_loadu_ps(&ew[e]), grow = _mm_add_ps(one, _mm_mul_ps(_mm_loadu_ps(&eh[e]), _mm_min_ps(w, one)));
		// metal folded onto itself carries more and more
		__m128 pk = _mm_loadu_ps(&epk[e]), ratio = _mm_mul_ps(L, _mm_loadu_ps(&ei[e])), full = _mm_max_ps(zero, _mm_sub_ps(one, _mm_mul_ps(_mm_max_ps(zero, _mm_sub_ps(ratio, pk)), _mm_set1_ps(4.5455f))));
		full = _mm_and_ps(full, _mm_cmpgt_ps(pk, zero));
		__m128 fmin = _mm_sub_ps(zero, _mm_mul_ps(_mm_mul_ps(_mm_loadu_ps(&efc[e]), grow), _mm_add_ps(one, _mm_mul_ps(_mm_set1_ps(9.0f), _mm_mul_ps(full, full))))), fmax = _mm_mul_ps(_mm_loadu_ps(&eft[e]), grow);
		__m128 fc = vclamp(fe, fmin, fmax), over = _mm_sub_ps(fe, fc);
		if (_mm_movemask_ps(_mm_cmpneq_ps(over, zero))) {
			__m128 dl = _mm_div_ps(over, _mm_max_ps(k, one)); L = _mm_max_ps(_mm_mul_ps(L0, _mm_set1_ps(0.10f)), _mm_add_ps(L, dl)); _mm_storeu_ps(&eL[e], L);
			__m128 ad = vabs(dl); _mm_storeu_ps(&ew[e], _mm_add_ps(w, _mm_mul_ps(ad, _mm_min_ps(_mm_loadu_ps(&ei[e]), _mm_set1_ps(33.3f))))); flow = _mm_add_ps(flow, _mm_mul_ps(ad, vabs(fc)));
		}
		__m128 u0 = _mm_sub_ps(_mm_load_ps(&v[B[0]].x), _mm_load_ps(&v[A[0]].x)), u1 = _mm_sub_ps(_mm_load_ps(&v[B[1]].x), _mm_load_ps(&v[A[1]].x)), u2 = _mm_sub_ps(_mm_load_ps(&v[B[2]].x), _mm_load_ps(&v[A[2]].x)), u3 = _mm_sub_ps(_mm_load_ps(&v[B[3]].x), _mm_load_ps(&v[A[3]].x));
		_MM_TRANSPOSE4_PS(u0, u1, u2, u3);
		__m128 vr = _mm_mul_ps(_mm_add_ps(_mm_add_ps(_mm_mul_ps(d0, u0), _mm_mul_ps(d1, u1)), _mm_mul_ps(d2, u2)), il), cap = _mm_mul_ps(_mm_set1_ps(0.6f), fmax);
		__m128 ft = _mm_add_ps(fc, vclamp(_mm_mul_ps(_mm_loadu_ps(&ec[e]), vr), _mm_sub_ps(zero, cap), cap)), s = _mm_mul_ps(ft, il);
		__m128 g0 = _mm_mul_ps(d0, s), g1 = _mm_mul_ps(d1, s), g2 = _mm_mul_ps(d2, s), g3 = zero;
		_MM_TRANSPOSE4_PS(g0, g1, g2, g3);
#define PUT(i, g) if (eOn[e + i]) { _mm_store_ps(&f[A[i]].x, _mm_add_ps(_mm_load_ps(&f[A[i]].x), g)); _mm_store_ps(&f[B[i]].x, _mm_sub_ps(_mm_load_ps(&f[B[i]].x), g)); }
		PUT(0, g0) PUT(1, g1) PUT(2, g2) PUT(3, g3)
#undef PUT
	}
	alignas(16) float q[4]; _mm_store_ps(q, flow); flowed += q[0] + q[1] + q[2] + q[3];
}

// The same, eight at a time, for processors that can (almost all since 2013): the numbers that come out are the same.
#define AVX __attribute__((target("avx2,fma")))
AVX static inline __m256 clamp8(__m256 x, __m256 a, __m256 b) { return _mm256_min_ps(_mm256_max_ps(x, a), b); }
AVX static inline void flip(__m256 &a, __m256 &b, __m256 &c, __m256 &d) { __m256 t0 = _mm256_unpacklo_ps(a, b), t1 = _mm256_unpackhi_ps(a, b), t2 = _mm256_unpacklo_ps(c, d), t3 = _mm256_unpackhi_ps(c, d); a = _mm256_shuffle_ps(t0, t2, 0x44); b = _mm256_shuffle_ps(t0, t2, 0xee); c = _mm256_shuffle_ps(t1, t3, 0x44); d = _mm256_shuffle_ps(t1, t3, 0xee); }
AVX static inline __m256 apart(const N4 *p, const int *A, const int *B) { return _mm256_sub_ps(_mm256_insertf128_ps(_mm256_castps128_ps256(_mm_load_ps(&p[B[0]].x)), _mm_load_ps(&p[B[4]].x), 1), _mm256_insertf128_ps(_mm256_castps128_ps256(_mm_load_ps(&p[A[0]].x)), _mm_load_ps(&p[A[4]].x), 1)); }
AVX void Car::edges8(int from, int to, N4 *f, float &flowed) {
	N4 *x = X.data(), *v = V.data(); const __m256 one = _mm256_set1_ps(1.0f), eps = _mm256_set1_ps(1e-10f), zero = _mm256_setzero_ps(), sign = _mm256_set1_ps(-0.0f); __m256 flow = zero;
	for (int e = from; e < to; e += 8) {
		if (!(*(uint64_t *)&eOn[e])) continue;
		const int *A = &ea[e], *B = &eb[e]; __m256 d0 = apart(x, A, B), d1 = apart(x, A + 1, B + 1), d2 = apart(x, A + 2, B + 2), d3 = apart(x, A + 3, B + 3); flip(d0, d1, d2, d3);
		__m256 l2 = _mm256_fmadd_ps(d0, d0, _mm256_fmadd_ps(d1, d1, _mm256_fmadd_ps(d2, d2, eps))), r = _mm256_rsqrt_ps(l2), il = _mm256_mul_ps(_mm256_mul_ps(_mm256_set1_ps(0.5f), r), _mm256_fnmadd_ps(_mm256_mul_ps(l2, r), r, _mm256_set1_ps(3.0f))), l = _mm256_mul_ps(l2, il);
		__m256 L = _mm256_loadu_ps(&eL[e]), k = _mm256_loadu_ps(&ek[e]), fe = _mm256_mul_ps(k, _mm256_sub_ps(l, L)), w = _mm256_loadu_ps(&ew[e]), grow = _mm256_fmadd_ps(_mm256_loadu_ps(&eh[e]), _mm256_min_ps(w, one), one), inv = _mm256_loadu_ps(&ei[e]);
		__m256 pk = _mm256_loadu_ps(&epk[e]), full = _mm256_max_ps(zero, _mm256_fnmadd_ps(_mm256_max_ps(zero, _mm256_fmsub_ps(L, inv, pk)), _mm256_set1_ps(4.5455f), one)); full = _mm256_and_ps(full, _mm256_cmp_ps(pk, zero, _CMP_GT_OQ));
		__m256 fmin = _mm256_xor_ps(sign, _mm256_mul_ps(_mm256_mul_ps(_mm256_loadu_ps(&efc[e]), grow), _mm256_fmadd_ps(_mm256_set1_ps(9.0f), _mm256_mul_ps(full, full), one))), fmax = _mm256_mul_ps(_mm256_loadu_ps(&eft[e]), grow), fc = clamp8(fe, fmin, fmax), over = _mm256_sub_ps(fe, fc);
		if (_mm256_movemask_ps(_mm256_cmp_ps(over, zero, _CMP_NEQ_UQ))) {
			__m256 dl = _mm256_div_ps(over, _mm256_max_ps(k, one)), ad = _mm256_andnot_ps(sign, dl); _mm256_storeu_ps(&eL[e], _mm256_max_ps(_mm256_mul_ps(_mm256_loadu_ps(&e0[e]), _mm256_set1_ps(0.10f)), _mm256_add_ps(L, dl)));
			_mm256_storeu_ps(&ew[e], _mm256_fmadd_ps(ad, _mm256_min_ps(inv, _mm256_set1_ps(33.3f)), w)); flow = _mm256_fmadd_ps(ad, _mm256_andnot_ps(sign, fc), flow);
		}
		__m256 u0 = apart(v, A, B), u1 = apart(v, A + 1, B + 1), u2 = apart(v, A + 2, B + 2), u3 = apart(v, A + 3, B + 3); flip(u0, u1, u2, u3);
		__m256 vr = _mm256_mul_ps(_mm256_fmadd_ps(d0, u0, _mm256_fmadd_ps(d1, u1, _mm256_mul_ps(d2, u2))), il), cap = _mm256_mul_ps(_mm256_set1_ps(0.6f), fmax), ft = _mm256_add_ps(fc, clamp8(_mm256_mul_ps(_mm256_loadu_ps(&ec[e]), vr), _mm256_xor_ps(sign, cap), cap)), s = _mm256_mul_ps(ft, il);
		s = _mm256_and_ps(s, _mm256_castsi256_ps(_mm256_cmpgt_epi32(_mm256_cvtepu8_epi32(_mm_loadl_epi64((const __m128i *)&eOn[e])), _mm256_setzero_si256())));
		__m256 g0 = _mm256_mul_ps(d0, s), g1 = _mm256_mul_ps(d1, s), g2 = _mm256_mul_ps(d2, s), g3 = zero; flip(g0, g1, g2, g3);
		__m128 h[8] = {_mm256_castps256_ps128(g0), _mm256_castps256_ps128(g1), _mm256_castps256_ps128(g2), _mm256_castps256_ps128(g3), _mm256_extractf128_ps(g0, 1), _mm256_extractf128_ps(g1, 1), _mm256_extractf128_ps(g2, 1), _mm256_extractf128_ps(g3, 1)};
		for (int i = 0; i < 8; i++) { float *a = &f[A[i]].x, *b = &f[B[i]].x; _mm_store_ps(a, _mm_add_ps(_mm_load_ps(a), h[i])); _mm_store_ps(b, _mm_sub_ps(_mm_load_ps(b), h[i])); }
	}
	alignas(32) float q[8]; _mm256_store_ps(q, flow); for (float a : q) flowed += a;
}
static bool wide() {      // does this processor, and the system on it, know the eight-wide registers?
	int r[4]; auto id = [&](int a, int b) { __asm__ __volatile__("cpuid" : "=a"(r[0]), "=b"(r[1]), "=c"(r[2]), "=d"(r[3]) : "a"(a), "c"(b)); };
	id(0, 0); if (r[0] < 7) return false; id(1, 0); if (!(r[2] & (1 << 27)) || !(r[2] & (1 << 12)) || !(r[2] & (1 << 28))) return false;
	unsigned lo_, hi_; __asm__ __volatile__("xgetbv" : "=a"(lo_), "=d"(hi_) : "c"(0)); if ((lo_ & 6) != 6) return false; id(7, 0); return r[1] & (1 << 5);
}

struct W3 { __m128 x, y, z; };
static inline W3 operator-(W3 a, W3 b) { return {_mm_sub_ps(a.x, b.x), _mm_sub_ps(a.y, b.y), _mm_sub_ps(a.z, b.z)}; }
static inline W3 operator+(W3 a, W3 b) { return {_mm_add_ps(a.x, b.x), _mm_add_ps(a.y, b.y), _mm_add_ps(a.z, b.z)}; }
static inline W3 operator*(W3 a, __m128 s) { return {_mm_mul_ps(a.x, s), _mm_mul_ps(a.y, s), _mm_mul_ps(a.z, s)}; }
static inline __m128 dot(W3 a, W3 b) { return _mm_add_ps(_mm_add_ps(_mm_mul_ps(a.x, b.x), _mm_mul_ps(a.y, b.y)), _mm_mul_ps(a.z, b.z)); }
static inline W3 cross(W3 a, W3 b) { return {_mm_sub_ps(_mm_mul_ps(a.y, b.z), _mm_mul_ps(a.z, b.y)), _mm_sub_ps(_mm_mul_ps(a.z, b.x), _mm_mul_ps(a.x, b.z)), _mm_sub_ps(_mm_mul_ps(a.x, b.y), _mm_mul_ps(a.y, b.x))}; }
static inline W3 pick(const N4 *p, const int *i) { __m128 a = _mm_load_ps(&p[i[0]].x), b = _mm_load_ps(&p[i[1]].x), c = _mm_load_ps(&p[i[2]].x), d = _mm_load_ps(&p[i[3]].x); _MM_TRANSPOSE4_PS(a, b, c, d); (void)d; return {a, b, c}; }
static inline void give(N4 *p, const int *i, W3 v) { __m128 a = v.x, b = v.y, c = v.z, d = _mm_setzero_ps(); _MM_TRANSPOSE4_PS(a, b, c, d); float *q = &p[i[0]].x; _mm_store_ps(q, _mm_add_ps(_mm_load_ps(q), a)); q = &p[i[1]].x; _mm_store_ps(q, _mm_add_ps(_mm_load_ps(q), b)); q = &p[i[2]].x; _mm_store_ps(q, _mm_add_ps(_mm_load_ps(q), c)); q = &p[i[3]].x; _mm_store_ps(q, _mm_add_ps(_mm_load_ps(q), d)); }

void Car::hinges(int from, int to, int every, N4 *f, float &flowed) {   // folding along the common edge of two triangles
	N4 *x = X.data(), *v = V.data(); __m128 flow = _mm_setzero_ps();
	const __m128 zero = _mm_setzero_ps(), one = _mm_set1_ps(1), eps = _mm_set1_ps(1e-12f), half = _mm_set1_ps(0.5f), pi = _mm_set1_ps(3.14159265f), hpi = _mm_set1_ps(1.57079633f), tpi = _mm_set1_ps(6.2831853f), many = _mm_set1_ps((float)every), visc = _mm_set1_ps(T.bendDamp * 0.02f), sign = _mm_castsi128_ps(_mm_set1_epi32((int)0x80000000));
	for (int h = from; h < to; h += 4) {
		if (!*(const uint32_t *)&hOn[h]) continue;
		const int *ia = &ha[h], *ib = &hb[h], *ic = &hc[h], *id = &hd[h]; W3 xa = pick(x, ia), E = pick(x, ib) - xa, ac = pick(x, ic) - xa, ad = pick(x, id) - xa;
		__m128 e2 = _mm_add_ps(dot(E, E), eps), ie = rsqrt(e2), el = _mm_mul_ps(e2, ie), lim = _mm_loadu_ps(&hA[h]); lim = _mm_mul_ps(lim, lim);
		W3 n1 = cross(E, ac), n2 = cross(ad, E); __m128 r1 = _mm_div_ps(el, _mm_max_ps(dot(n1, n1), lim)), r2 = _mm_div_ps(el, _mm_max_ps(dot(n2, n2), lim));
		W3 uc = n1 * r1, ud = n2 * r2; __m128 s = _mm_mul_ps(dot(cross(n1, n2), E), ie), co = dot(n1, n2);
		__m128 ax = vabs(co), ay = vabs(s), mn = _mm_min_ps(ax, ay), mx = _mm_add_ps(_mm_max_ps(ax, ay), _mm_set1_ps(1e-20f)), r = _mm_div_ps(mn, mx), q2 = _mm_mul_ps(r, r);
		__m128 th = _mm_add_ps(_mm_mul_ps(_mm_mul_ps(_mm_sub_ps(_mm_mul_ps(_mm_add_ps(_mm_mul_ps(_mm_set1_ps(-0.0464964749f), q2), _mm_set1_ps(0.15931422f)), q2), _mm_set1_ps(0.327622764f)), q2), r), r);
		__m128 m = _mm_cmpgt_ps(ay, ax); th = _mm_or_ps(_mm_and_ps(m, _mm_sub_ps(hpi, th)), _mm_andnot_ps(m, th)); m = _mm_cmplt_ps(co, zero); th = _mm_or_ps(_mm_and_ps(m, _mm_sub_ps(pi, th)), _mm_andnot_ps(m, th)); th = _mm_xor_ps(th, _mm_and_ps(s, sign));
		__m128 t0 = _mm_loadu_ps(&h0[h]), d = _mm_sub_ps(th, t0); d = _mm_sub_ps(d, _mm_and_ps(_mm_cmpgt_ps(d, pi), tpi)); d = _mm_add_ps(d, _mm_and_ps(_mm_cmplt_ps(d, _mm_sub_ps(zero, pi)), tpi));
		__m128 k = _mm_loadu_ps(&hk[h]), my = _mm_loadu_ps(&hm[h]), mo = _mm_mul_ps(k, d), mc = vclamp(mo, _mm_sub_ps(zero, my), my), ov = _mm_sub_ps(mo, mc);
		if (_mm_movemask_ps(_mm_cmpneq_ps(ov, zero))) { __m128 o = _mm_div_ps(ov, _mm_max_ps(k, eps)); _mm_storeu_ps(&h0[h], _mm_add_ps(t0, o)); flow = _mm_add_ps(flow, _mm_mul_ps(vabs(o), my)); }
		__m128 i2 = _mm_mul_ps(ie, ie), tc = _mm_mul_ps(dot(ac, E), i2), td = _mm_mul_ps(dot(ad, E), i2);
		W3 ub = (uc * tc + ud * td) * _mm_set1_ps(-1), ua = (uc + ud + ub) * _mm_set1_ps(-1);
		__m128 rate = _mm_add_ps(_mm_add_ps(dot(uc, pick(v, ic)), dot(ud, pick(v, id))), _mm_add_ps(dot(ub, pick(v, ib)), dot(ua, pick(v, ia)))), hm_ = _mm_mul_ps(my, half);
		mc = _mm_mul_ps(_mm_sub_ps(mc, vclamp(_mm_mul_ps(_mm_mul_ps(rate, k), visc), _mm_sub_ps(zero, hm_), hm_)), many); (void)one;
		give(f, ic, uc * mc); give(f, id, ud * mc); give(f, ib, ub * mc); give(f, ia, ua * mc);
	}
	alignas(16) float q[4]; _mm_store_ps(q, flow); flowed += q[0] + q[1] + q[2] + q[3];
}

// angle of a bend from its sine and cosine, good to a hundred thousandth; the rest angles are taken with the same formula
static inline __m128 angle4(__m128 s, __m128 c) {      // s >= 0
	__m128 ax = vabs(c), mn = _mm_min_ps(ax, s), mx = _mm_add_ps(_mm_max_ps(ax, s), _mm_set1_ps(1e-20f)), r = _mm_div_ps(mn, mx), q = _mm_mul_ps(r, r), t = _mm_set1_ps(0.0208351f);
	for (float k : {-0.085133f, 0.180141f, -0.3302995f, 0.999866f}) t = _mm_add_ps(_mm_mul_ps(t, q), _mm_set1_ps(k)); t = _mm_mul_ps(t, r);
	__m128 m = _mm_cmpgt_ps(s, ax); t = _mm_or_ps(_mm_and_ps(m, _mm_sub_ps(_mm_set1_ps(1.57079633f), t)), _mm_andnot_ps(m, t)); m = _mm_cmplt_ps(c, _mm_setzero_ps()); return _mm_or_ps(_mm_and_ps(m, _mm_sub_ps(_mm_set1_ps(3.14159265f), t)), _mm_andnot_ps(m, t));
}
float angleOf(float s, float c) { return _mm_cvtss_f32(angle4(_mm_set1_ps(s), _mm_set1_ps(c))); }

void Car::rods(int from, int to, N4 *f, float &flowed) {   // bending of the frame members
	N4 *x = X.data(); const __m128 zero = _mm_setzero_ps(), one = _mm_set1_ps(1), eps = _mm_set1_ps(1e-18f); __m128 flow = zero;
	for (int i = from; i < to; i += 4) {
		if (!*(const uint32_t *)&rOn[i]) continue; W3 b = pick(x, &rb[i]), p = b - pick(x, &ra[i]), q = pick(x, &rc[i]) - b;
		__m128 lp = rsqrt(_mm_add_ps(dot(p, p), eps)), lq = rsqrt(_mm_add_ps(dot(q, q), eps)); W3 ph = p * lp, qh = q * lq, t = cross(ph, qh); __m128 s2 = dot(t, t), is = rsqrt(_mm_add_ps(s2, eps)), s = _mm_mul_ps(s2, is), c = dot(ph, qh), a = angle4(s, c);
		__m128 w = _mm_loadu_ps(&rw[i]), k = _mm_loadu_ps(&rk[i]), r = _mm_loadu_ps(&r0[i]), my = _mm_mul_ps(_mm_loadu_ps(&rm[i]), _mm_sub_ps(one, _mm_mul_ps(_mm_sub_ps(one, _mm_loadu_ps(&rs[i])), _mm_min_ps(one, _mm_mul_ps(w, _mm_set1_ps(3.0f))))));
		const int on = *(const int *)&rOn[i]; __m128 ok = _mm_and_ps(_mm_cmpgt_ps(s, _mm_set1_ps(1e-6f)), _mm_castsi128_ps(_mm_cmpgt_epi32(_mm_cvtepu8_epi32(_mm_cvtsi32_si128(on)), _mm_setzero_si128())));
		__m128 mo = _mm_and_ps(ok, _mm_mul_ps(k, _mm_sub_ps(a, r))), mc = vclamp(mo, _mm_sub_ps(zero, my), my), ov = _mm_sub_ps(mo, mc);
		if (_mm_movemask_ps(_mm_cmpneq_ps(ov, zero))) { __m128 o = _mm_div_ps(ov, _mm_max_ps(k, _mm_set1_ps(1e-9f))), ao = vabs(o); _mm_storeu_ps(&r0[i], _mm_add_ps(r, o)); _mm_storeu_ps(&rw[i], _mm_add_ps(w, ao)); flow = _mm_add_ps(flow, _mm_mul_ps(ao, my)); }
		t = t * is; mc = _mm_sub_ps(zero, mc); W3 fc = cross(t, qh) * _mm_mul_ps(mc, lq), fa = cross(t, ph) * _mm_mul_ps(mc, lp); give(f, &rc[i], fc); give(f, &ra[i], fa); give(f, &rb[i], (fa + fc) * _mm_set1_ps(-1));
	}
	alignas(16) float q[4]; _mm_store_ps(q, flow); flowed += q[0] + q[1] + q[2] + q[3];
}

// The forces inside the body, shared out among a few threads: each takes an equal share of every kind of member and adds up
// its own forces, which are put together at the end. How many threads are worth it depends on the computer and on what else
// it has to do, so that is measured while it runs.
void Car::members(World &W, bool alone) {
	bool fold = stepNo % T.fold == 0 && !(T.off & 1); int lanes = alone ? 1 : W.lanesNow(fold);
	struct Job { Car *c; int n; bool fold; float flow[World::LANES]; } j; j.c = this; j.n = lanes; j.fold = fold; for (float &q : j.flow) q = 0;
	for (int k = 1; k < lanes; k++) if (G[k - 1].size() != F.size()) G[k - 1].resize(F.size());
	auto work = [](void *a, int k) {
		Job &q = *(Job *)a; Car &c = *q.c; N4 *f = k ? c.G[k - 1].data() : c.F.data(); std::memset(f, 0, sizeof(N4) * c.nn);
		auto cut = [&](int n, int i) { return i >= q.n ? n : (int)((int64_t)n * i / q.n) & ~7; }; float flow = 0;
		static const bool eight = wide() && !getenv("CRASH_NARROW"); if (eight) c.edges8(cut(c.ne, k), cut(c.ne, k + 1), f, flow); else c.edges(cut(c.ne, k), cut(c.ne, k + 1), f, flow); if (q.fold) c.hinges(cut(c.nh, k), cut(c.nh, k + 1), T.fold, f, flow); if (!(T.off & 2)) c.rods(cut(c.nr, k), cut(c.nr, k + 1), f, flow); q.flow[k] = flow;
	};
	auto t0 = std::chrono::steady_clock::now(); if (lanes > 1) W.crew->run(lanes, work, &j); else work(&j, 0);
	for (int k = 1; k < lanes; k++) { const N4 *g = G[k - 1].data(); for (int i = 0; i < nn; i++) _mm_store_ps(&F[i].x, _mm_add_ps(_mm_load_ps(&F[i].x), _mm_load_ps(&g[i].x))); }
	for (int k = 0; k < lanes; k++) plastic += j.flow[k];
	if (!alone) W.lanesTook(lanes, fold, std::chrono::duration<float>(std::chrono::steady_clock::now() - t0).count());
}

// Every number of threads is tried for a few steps now and then; in between the one that was quickest does the work.
int World::lanesNow(bool fold) {
	int most = crew && solo ? std::min({LANES, threads, (int)crew->men.size() + 1}) : 1; if (most < 2) return 1;
	if (fold) return std::min(best, most);
	int n = laneBeat++ % 1536; return n < 24 * most ? n / 24 + 1 : std::min(best, most);
}
void World::lanesTook(int lanes, bool fold, float s) {
	if (fold || !crew || !solo) return; float &q = took[lanes - 1]; q = q > 0 ? q + (std::min(s, q * 4) - q) * 0.08f : s; int k = laneBeat % 1536; if (k > 0 && k % 24 != 0) return;
	best = 1; for (int i = 1; i < LANES; i++) if (took[i] > 0 && took[i] < took[best - 1] * 0.97f) best = i + 1;
}

}   // namespace crash
