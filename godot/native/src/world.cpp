// Time stepping: a car is one rigid body on its suspension until something touches it, and sheet metal from then on
// until it has come to rest in its new shape.
#include "crash.h"
#include "crew.h"
#include <chrono>

namespace crash {

void Car::say(const World &W, int kind, V3 p, V3 v, float s) { if (said.size() < 60) said.push_back({kind, (float)W.t, v3((float)(O.x + p.x), (float)(O.y + p.y), (float)(O.z + p.z)), v, s, index}); }

static inline bool isGlass(int g) { return g == G_GLASS_L || g == G_GLASS_R || g == G_SIDEGLASS || g == G_BACKLIGHT; }

void Car::breaks(World &W) {
	bool any = false; float lost = 0; V3 where = {0, 0, 0}; int nlost = 0;
	auto cut = [&](int e) { eOn[e] = 0; ek[e] = ec[e] = 0; efc[e] = eft[e] = 1; };
	auto killTri = [&](int t) {
		if (t < 0 || !triOn[t]) return; triOn[t] = 0; any = true;
		for (int j = 0; j < 3; j++) { int e = triE[3 * t + j]; if (e < 0) continue; int o = eT[2 * e] == t ? eT[2 * e + 1] : eT[2 * e]; if (o < 0 || !triOn[o]) cut(e); }
	};
	// a roof post that is bent fast tears at its joint, together with the sheet around it
	for (int i = 0; i < nr; i++) if (rOn[i]) {
		rq[i] = std::max((rw[i] - rwp[i]) / (10 * T.dt), rq[i] * 0.97f); rwp[i] = rw[i]; if (rType[i] != B_PILLAR || M->pos[rb[i]].y < 0.5f * M->roof) { if (rw[i] > 2.6f) rOn[i] = 0; continue; }
		float most = (T.post + 1.2f * (1 - clampf((rq[i] - 10) / 15, 0, 1))) * (mat(fitQ).r[1].y < 0.2f ? 1.9f : 1.0f); if (rw[i] < most) continue;      // a car on its roof crushes it
		{ V3 t = tmul(mat(fitQ), cross(xyz(X[rb[i]]) - xyz(X[ra[i]]), xyz(X[rc[i]]) - xyz(X[rb[i]]))); if (rw[i] < most * (1 + 1.7f * (1 - std::fabs(t.x) / (len(t) + 1e-9f)))) continue; }      // bent along the car it folds; bent sideways its seams open
		rOn[i] = 0; postsTorn++; int n0 = rb[i]; V3 q = M->pos[n0]; any = true; lost += 60e3f; where += xyz(X[n0]); nlost++;
		for (int e = 0; e < ne; e++) if (eOn[e] && eType[e] < 254 && (ea[e] == n0 || eb[e] == n0) && (eType[e] >= B_WELD || M->pos[ea[e] == n0 ? eb[e] : ea[e]].y > q.y - 0.02f)) { if (eType[e] < B_WELD) brokenBeams++; cut(e); }
		for (int t = 0; t < M->nt; t++) if (triOn[t] && (M->grp[t] == G_SHELL || M->grp[t] == G_ROOF)) { const int *v = &M->tri[3 * t]; if (len2(M->pos[v[0]] - q) < 0.012f || len2(M->pos[v[1]] - q) < 0.012f || len2(M->pos[v[2]] - q) < 0.012f) killTri(t); }
	}
	if (!roofOff && posts && postsTorn >= 3 && postsTorn * 2 > posts) {   // too few posts left: the rest of the seam opens and the roof is free
		roofOff = any = true; V3 c = {0, 0, 0}; int n = 0; for (int i = 0; i < nn; i++) if (top[i]) { c += xyz(X[i]); n++; }
		for (int e = 0; e < ne; e++) if (eOn[e] && eType[e] < 254 && top[ea[e]] != top[eb[e]]) cut(e);
		for (int t = 0; t < M->nt; t++) if (triOn[t]) { const int *v = &M->tri[3 * t]; int k = top[v[0]] + top[v[1]] + top[v[2]]; if (k == 1 || k == 2 || (k == 3 && M->grp[t] != G_ROOF)) killTri(t); }
		if (n) { lost += 150e3f; where += c * (1.0f / n); nlost++; }
	}
	for (int e = 0; e < ne; e++) {
		if (!eOn[e]) continue; bool br = false; uint8_t ty = eType[e];
		if (ty == 255) {
			int g = eGrp[e];
			if (isGlass(g)) br = ew[e] > ebr[e]; else if (g == G_SCREEN) br = eL[e] > e0[e] * (1 + ebr[e]) || ew[e] > 0.35f; else br = eL[e] > e0[e] * (1 + ebr[e]) || ew[e] > 3.2f;
			if (br) { int t0 = eT[2 * e], t1 = eT[2 * e + 1]; if (isGlass(g) || g == G_SCREEN) for (int t : {t0, t1}) if (t >= 0 && pane[t] >= 0) paneHurt[pane[t]]++; }
		} else if (ty == B_SEAM || ty == B_BOND) br = eL[e] - e0[e] > ebr[e];
		else br = eL[e] > e0[e] * (1 + ebr[e]) || ew[e] > (ty == B_PILLAR ? 0.9f : 4.0f);
		if (br) { cut(e); any = true; V3 m = (xyz(X[ea[e]]) + xyz(X[eb[e]])) * 0.5f; if (ty != 255 && ty < B_WELD) { brokenBeams++; lost += eft[e]; where += m; nlost++; } else if (ty == B_HINGE || ty == B_LATCH) { lost += 20e3f; where += m; nlost++; } if (ty == 255) { killTri(eT[2 * e]); killTri(eT[2 * e + 1]); } }
	}
	for (size_t p = 0; p < paneOn.size(); p++) if (paneOn[p]) {
		int g = -1; V3 c = {0, 0, 0}, v = {0, 0, 0}; int n = 0; if (paneHurt[p] < 3) continue;
		for (int t = 0; t < M->nt; t++) if (pane[t] == (int)p) { g = M->grp[t]; if (triOn[t]) { c += xyz(X[M->tri[3 * t]]); v += xyz(V[M->tri[3 * t]]); n++; } }
		if (g == G_SCREEN) { glassCrack[g] = std::min(1.0f, paneHurt[p] / 24.0f); continue; }     // laminated: cracks and stays
		for (int t = 0; t < M->nt; t++) if (pane[t] == (int)p) killTri(t);
		paneOn[p] = 0; glassGone[g] = true; if (n) say(W, EV_GLASS, c * (1.0f / n), v * (1.0f / n), (float)g);
	}
	if (any) {
		for (int h = 0; h < nh; h++) if (hOn[h]) { int e = hEdge[h]; if (e < 0 || !eOn[e] || !triOn[hT[2 * h]] || !triOn[hT[2 * h + 1]]) { hOn[h] = 0; hk[h] = 0; hm[h] = 0; } }
		topo = true; if (nlost) say(W, EV_BREAK, where * (1.0f / nlost), frameV(), lost);
	}
}

void Car::split(World &W) {   // which parts are still joined
	(void)W; topo = false; std::vector<int> p(nn); for (int i = 0; i < nn; i++) p[i] = i;
	auto find = [&](int a) { while (p[a] != a) { p[a] = p[p[a]]; a = p[a]; } return a; };
	std::vector<int> deg(nn, 0); for (int e = 0; e < ne; e++) if (eOn[e]) { deg[ea[e]]++; deg[eb[e]]++; int a = find(ea[e]), b = find(eb[e]); if (a != b) p[a] = b; }
	if (engOn) { int first = -1; for (size_t k = 0; k < mountOn.size(); k++) if (mountOn[k]) { int a = find(M->mounts[k]); if (first < 0) first = a; else if (find(first) != a) p[a] = find(first); } }
	std::vector<float> mc(nn, 0); for (int i : M->cabin) mc[find(i)] += mass[i]; int main = 0; for (int i = 0; i < nn; i++) if (mc[i] > mc[main]) main = i;
	std::vector<int> id(nn, -1); id[main] = 0; int k = 1; for (int i = 0; i < nn; i++) { if (nodeOn[i] && !deg[i]) { nodeOn[i] = 0; } int r = find(i); if (id[r] < 0) id[r] = k++; island[i] = id[r]; } islands = k;
	int all[G_COUNT] = {}, gone[G_COUNT] = {}; for (int t = 0; t < M->nt; t++) { int g = M->grp[t]; if (g >= 0 && g < G_COUNT) { all[g]++; gone[g] += island[M->tri[3 * t]] != 0; } }
	partsOff = 0; for (int g = 0; g < G_COUNT; g++) if (all[g] && gone[g] * 10 > all[g] * 6) partsOff |= 1 << g;      // which parts came off whole
}

void Car::drive(World &W, float dt) {
	V3 fv = frameV(); Q q = soft ? fitQ : H.q; M3 R = mat(q); V3 fw = col(R, 0), sd = col(R, 2), up = col(R, 1);
	// the ground may run away under the wheels: what the engine, the brakes and the wheel feel is the speed over it
	float mu = 0; V3 gv = {0, 0, 0}; int on = 0; for (int i = 0; i < 4; i++) if (wh[i].ground && wh[i].surf >= 0 && wh[i].surf < (int)W.shapes.size()) { Shape &g = W.shapes[wh[i].surf]; mu += g.mu; on++; if (g.kind || len2(g.belt) > 0) gv += surfaceVel(g, wh[i].b.x - (g.c - O)); }
	if (on) fv -= gv * (1.0f / on); float v = dot(fv, fw), av = std::fabs(v);
	// S first brakes and then backs up
	float gas = ctl.gas, brk = ctl.brake; if (!reverse && ctl.brake > 0.1f && ctl.gas < 0.1f && v < 0.8f) reverse = true; else if (reverse && ctl.gas > 0.1f && v > -0.8f) reverse = false;
	if (reverse) { if (ctl.gas > 0.1f && v < -0.8f) { gas = 0; brk = ctl.gas; } else { gas = ctl.brake; brk = 0; } }
	 mu = on ? mu / on * set.mu : 1.0f; grip_ += (mu - grip_) * std::min(1.0f, dt * 12);
	// steering: at speed the front wheels follow the way the car really goes, the key adds to it
	V3 wv = soft ? v3(0, 0, 0) : H.w; float yaw = dot(wv, up), xf = std::max(0.5f, wh[0].off.x), wb = std::max(1.5f, wh[0].off.x - wh[2].off.x), lat = dot(fv, sd), beta = av > 3.0f && v > 0 ? std::atan2(lat - yaw * xf, av) : 0.0f, body = av > 3.0f && v > 0 ? std::atan2(lat, av) : 0.0f; if (std::fabs(gv.z) > 0.02f) beta = body = 0;      // carried sideways by the ring: nothing to counter
	bool sliding = ctl.hand > 0.3f || (drift > 0.25f && std::fabs(body) > 0.16f && ctl.gas > 0.2f && av > 4); drift += sliding ? dt * 6 * (1 - drift) : -dt * 2.2f * drift;
	float turn_ = wb * (grip_ * W.gravity * 1.05f) / std::max(av * av, 1.0f) + 0.02f + 0.03f * grip_, lock = std::min(0.60f, turn_ + 0.16f * drift), help = clampf((av - 3) / 6, 0, 1) * (0.72f + 0.15f * drift);
	float want = clampf(ctl.steer * lock + clampf(beta, -0.60f, 0.60f) * help, -0.66f, 0.66f), rate = 3.4f * dt * (1 + 2.0f * std::fabs(want - steer));
	{   // hands off the keys: the wheel is held so that the car keeps the way it is going
		bool ring = false; for (int i = 0; i < 4; i++) if (wh[i].ground && wh[i].surf >= 0 && wh[i].surf < (int)W.shapes.size() && W.shapes[wh[i].surf].type == Shape::LOOP) ring = true;
		float head = ring ? -std::asin(clampf(fw.z, -1, 1)) : std::atan2(-fw.z, fw.x); if (ring && std::fabs(head) < 0.4f && std::fabs(ctl.steer) < 0.02f) { aimed = true; aimYaw = 0; }
		else if (std::fabs(ctl.steer) > 0.02f || drift > 0.1f || soft || up.y < 0.9f || av < 2 || std::fabs(yaw) > 0.12f || std::fabs(body) > 0.1f) aimed = false; else if (!aimed) { aimed = true; aimYaw = head; }
		if (aimed) { float e = head - aimYaw; e -= 6.2831853f * std::round(e / 6.2831853f); want += clampf((e * 1.5f + yaw * 0.12f) * std::min(1.0f, 24.0f / std::max(av, 1.0f)), -0.06f, 0.06f) * (v > 0 ? 1.0f : -1.0f); }
		steer += clampf(want - steer, -rate, rate);
	}
	float P = set.power * (1 + ctl.boost), top = set.top * (1 + 0.8f * ctl.boost); int nd = 0; float om = 0; for (int i = 0; i < 4; i++) { wh[i].driven = set.drive == 2 || (set.drive == 0) == (i < 2); if (wh[i].on && wh[i].driven) { nd++; om += std::fabs(dot(wh[i].b.w, col(mat(wh[i].b.q), 2))); } } om = nd ? om / nd : 0;
	float r = wh[0].r, mg = W.gravity * M->mass, Fmax = std::min(P / std::max(av, 6.0f), 0.95f * mg), lim = clampf((top - v) * 0.5f, 0, 1); if (reverse) { Fmax = std::min(Fmax, 0.40f * mg); lim = clampf((11.0f + v) * 0.5f, 0, 1); } if (engDead) Fmax = 0; driveT = gas * Fmax * lim * r;
	float bt = brk * mg * 1.25f * r * 0.25f;
	for (int i = 0; i < 4; i++) {
		Wheel &w = wh[i]; w.steer = steer; w.torque = 0; w.brake = bt * (i < 2 ? 1.25f : 0.75f); if (gas < 0.02f && brk < 0.02f && ctl.hand < 0.02f && !engDead) w.brake += 0.03f * mg * r * 0.25f * std::min(1.0f, av);       // engine braking
		if (v > top * 1.06f + 1) w.brake += 0.30f * mg * r * 0.25f;      // driven faster than it can turn
		if (w.brake > 1 && av > 2.5f) { float s = std::fabs(w.slip); if (s > 0.12f && ctl.hand < 0.1f) w.brake *= clampf(1 - (s - 0.12f) * 9, 0.03f, 1); }     // anti-lock
		if (i >= 2 && ctl.hand > 0.05f) w.brake += ctl.hand * mg * r * 0.55f;
		{ float jam = clampf((w.moved - 0.05f) * 11, 0, 1) + (w.crushed > 0.03f ? 0.25f : 0); if (engDead && w.driven) jam += 0.10f; w.brake += jam * mg * r * 0.24f; }      // a wheel the bodywork was pushed into does not roll, nor does one on a dead engine roll freely
		if (w.driven && w.on && nd && driveT > 0 && !(i >= 2 && ctl.hand > 0.3f)) { float s = std::fabs(w.slip) * std::max(1.0f, av) / std::max(av, 3.0f), hold = 0.09f + (set.drive == 0 ? 0.04f : 0.26f) * drift; float cut = clampf(1 - (s - hold) * 9, 0.05f, 1); w.torque = (reverse ? 1.0f : -1.0f) * driveT / nd * cut; }
	}
	float thrust = ctl.boost > 0.01f ? ctl.boost * 0.35f * mg * lim : 0; if (gas > 0.02f && !reverse && !engDead) thrust += gas * set.rocket * M->mass * lim;      // rockets push the car itself
	if (thrust > 0) { if (!soft) H.f += fw * thrust; else for (int i : M->cabin) if (island[i] == 0) add(F[i], fw * (thrust * mass[i] / std::max(cabM, 1.0f))); }
	if (!soft && on >= 2) {   // stability aid: the car turns as the wheels ask, less so in a slide
		float most = 0.92f * grip_ * W.gravity / std::max(av, 3.0f), path = clampf(-v * std::tan(clampf(ctl.steer * lock, -0.6f, 0.6f)) / wb, -most, most), lim_ = 0.30f * grip_ * mg * wb * clampf((av - 4) / 8, 0, 1);
		float slide = path + 2.6f * (clampf(-0.52f * ctl.steer - body, -0.7f, 0.7f)), ask = (path + 2.5f * (clampf(body, -0.09f, 0.09f) - body)) * (1 - drift) + slide * drift; if (v < 0) ask = path;
		H.t += up * (clampf((ask - yaw) * H.I.y * 5.0f, -lim_, lim_) * (1 - 0.3f * drift));
	}
	float target = clampf(900 + om * 60 / 6.2831853f * 3.6f * (av < 9 ? 3.4f : av < 17 ? 2.2f : av < 28 ? 1.5f : av < 42 ? 1.1f : 0.8f), 800, 7000); if (gas > 0.1f) target = std::max(target, 1800.0f + 900 * gas); rpm += (target - rpm) * std::min(1.0f, dt * 9);
}

void Car::stepSoft(World &W, float dt) {
	softTime += dt; stepNo++;
	if (inEng.size() != (size_t)nn) {   // members that pass the engine at rest are not pushed out of it
		inEng.assign(nn, 0); if (engOn) { M3 R = mat(eng.q); V3 h = engHalf() + v3(0.01f, 0.01f, 0.01f); for (int i = 0; i < nn; i++) { V3 l = tmul(R, xyz(X[i]) - eng.x); inEng[i] = std::fabs(l.x) < h.x && std::fabs(l.y) < h.y && std::fabs(l.z) < h.z; } }
	}
	// what lies close by is looked up every few steps, beside the forces when there is a thread to spare
	struct Look { Car *c; World *w; float dt; } look{this, &W, dt};
	auto search = [](void *a, int k) {
		Look &q = *(Look *)a; Car &c = *q.c; if (k == 0) { c.members(*q.w, true); return; }
		if (c.stepNo % 8 == 1 || c.near.empty()) { float vm = 0; for (int i = 0; i < c.nn; i += 7) vm = std::max(vm, len2(xyz(c.V[i]))); vm = std::sqrt(vm); float sv = 0; for (auto &s : q.w->shapes) if (s.on && s.kind) sv = std::max(sv, len(s.v) + std::fabs(s.speed) + len(s.w) * std::min(s.radius, 8.0f)); c.nearby(*q.w, 0.02f + 8 * q.dt * (vm + sv) * 1.2f); }
		if (c.stepNo % 24 == 3) c.pairs();
	};
	bool due = stepNo % 8 == 1 || stepNo % 24 == 3 || near.empty();
	if (due && W.crew && W.solo && W.threads > 1 && W.crew->up) W.crew->run(2, search, &look); else { if (due) search(&look, 1); members(W, false); }
	eng.f = v3(0, -W.gravity * eng.m, 0); eng.t = v3(0, 0, 0);
	if (engOn) {
		M3 R = mat(eng.q); int left = 0; float slip = 0;
		for (size_t k = 0; k < mountOn.size(); k++) if (mountOn[k]) {
			left++; int i = M->mounts[k]; V3 r = mul(R, mountE[k] + mountO[k]), p = eng.x + r, d = xyz(X[i]) - p, u = xyz(V[i]) - eng.at(p); float ks = std::min(2.0e6f, 0.12f * mass[i] / (dt * dt)), cs = 0.5f * std::sqrt(ks * mass[i]), fy = 21e3f * M->strength; V3 f = d * ks; float fl = len(f); if (fl > fy) { V3 o = d * ((fl - fy) / (fl)); mountO[k] += tmul(R, o); f = f * (fy / fl); } float gave = len(mountO[k]); slip = std::max(slip, gave); if (gave > 0.15f) { mountOn[k] = 0; continue; } V3 fd = u * cs; float dl = len(fd); if (dl > fy) fd = fd * (fy / dl); f += fd; eng.force(f, p); add(F[i], -f);
		}
		if (slip > 0.05f) engDead = true;      // shoved off its mounts: hoses, belts and wires are torn, it does not run any more
		if (!left && engQ.w > -2) { if (engQ.w != 9) { say(W, EV_ENGINE, eng.x, eng.v, 0); engQ.w = 9; engDead = true; } }
	}
	drive(W, dt); field(W, dt); wheels(W, dt);
	{   // speeds
		__m128 h = _mm_set1_ps(dt), g = _mm_set_ps(0, 0, -W.gravity * dt, 0); const __m128 mask = _mm_castsi128_ps(_mm_set_epi32(0, -1, -1, -1));
		for (int i = 0; i < nn; i++) { __m128 x = _mm_load_ps(&X[i].x), w = _mm_shuffle_ps(x, x, 0xff), v = _mm_load_ps(&V[i].x); v = _mm_add_ps(_mm_add_ps(v, g), _mm_mul_ps(_mm_mul_ps(_mm_load_ps(&F[i].x), w), h)); _mm_store_ps(&V[i].x, _mm_and_ps(v, mask)); }
		if (stepNo % 4 == 0) {   // no scrap of metal leaves the car faster than the blow itself could throw it: a part crushed to nothing would otherwise shoot off and take the car with it
			fastest = std::max(fastest * (1 - 2 * dt), len(H.v)); float most = 110 + 1.6f * fastest; __m128 mid = _mm_set_ps(0, H.v.z, H.v.y, H.v.x), cap = _mm_set1_ps(most * most);
			for (int i = 0; i < nn; i++) { __m128 v = _mm_load_ps(&V[i].x), d = _mm_sub_ps(v, mid), l = _mm_dp_ps(d, d, 0x7f); if (_mm_comigt_ss(_mm_sub_ss(l, cap), _mm_setzero_ps()) || _mm_comineq_ss(l, l)) { float q = _mm_cvtss_f32(l); if (std::isfinite(q)) v = _mm_add_ps(mid, _mm_mul_ps(d, _mm_set1_ps(most / std::sqrt(q)))); else { v = mid; const __m128 x = _mm_load_ps(&X[i].x); if (!std::isfinite(X[i].x + X[i].y + X[i].z)) _mm_store_ps(&X[i].x, _mm_blend_ps(_mm_set_ps(0, H.x.z, H.x.y, H.x.x), x, 8)); } _mm_store_ps(&V[i].x, _mm_and_ps(v, mask)); } }
		}
	}
	if (engOn) eng.push(dt);
	if (stepNo % 16 == 1 || engN.empty()) bodiesNear(dt);
	if (!(T.off & 4)) selfContact(dt);
	if (!(T.off & 16)) nodeBodies(W, dt);
	if (engOn) rigidShapes(W, eng, engHalf(), T.engineGap, dt);
	if (engOn) {      // a press breaks the block: it gives way along the axis that stands upright
		engSqueeze += (std::min(engTop, engLow) / dt - engSqueeze) * 0.02f; engTop = engLow = 0;
		if (engSqueeze > 110e3f * M->strength) { M3 R = mat(eng.q); float ax = std::fabs(col(R, 0).y), ay = std::fabs(col(R, 1).y), az = std::fabs(col(R, 2).y); float &g = ay >= ax && ay >= az ? engS.y : ax >= az ? engS.x : engS.z; g = std::max(0.40f, g - 0.7f * dt); engDead = true; }
	}
	nodeShapes(W, dt);
	{   // places
		__m128 h = _mm_set1_ps(dt); for (int i = 0; i < nn; i++) _mm_store_ps(&X[i].x, _mm_add_ps(_mm_load_ps(&X[i].x), _mm_mul_ps(_mm_load_ps(&V[i].x), h)));
	}
	if (engOn) eng.move(dt);
	if (stepNo % 10 == 5) { breaks(W); if (topo && stepNo % 40 == 5) split(W); }
	if (stepNo % 100 == 50 && softTime < 4) {   // how far the wheels were pushed from their places in the car
		fit(); M3 R = mat(fitQ); for (int k = 0; k < 4; k++) if (wh[k].on) { V3 l = tmul(R, wh[k].b.x - fitC) - M->whC[k]; Wheel &w = wh[k];
			float c = clampf((l.y - 0.09f) * 2.6f, 0, 0.62f); if (c > w.camber) { w.aim = norm(mul(rotv(v3((M->whC[k].z > 0 ? -1.0f : 1.0f) * (c - w.camber), 0, 0)), w.aim)); w.camber = c; }      // pushed up past its stops: the arms bend and the wheel spreads
			l.y *= l.y > 0 ? 1.45f : 0.3f; if (k < 2) l.z *= 0.8f; float d2 = 0, mt = 0; Anchor A; anchorOf(k, A); for (int i : M->anchor[k]) { V3 r = xyz(X[i]) - A.c - mul(A.R, M->pos[i] - w.ac); d2 += mass[i] * len2(r); mt += mass[i]; } w.torn = std::sqrt(d2 / std::max(mt, 1e-3f)); w.moved = len(l) * clampf(w.torn / 0.03f, 0.2f, 1); }
	}
	if (stepNo % 20 == 10) {   // how much is still going on inside the car
		V3 c = {0, 0, 0}, p = {0, 0, 0}; float mt = 0; for (int i = 0; i < nn; i++) if (island[i] == 0 && nodeOn[i]) { c += xyz(X[i]) * mass[i]; p += xyz(V[i]) * mass[i]; mt += mass[i]; } c = c * (1 / mt); p = p * (1 / mt); V3 L = {0, 0, 0}; float xx = 1, yy = 1, zz = 1, xy = 0, xz = 0, yz = 0;
		for (int i = 0; i < nn; i++) if (island[i] == 0 && nodeOn[i]) { V3 r = xyz(X[i]) - c; float m = mass[i]; L += cross(r, xyz(V[i]) - p) * m; xx += m * (r.y * r.y + r.z * r.z); yy += m * (r.x * r.x + r.z * r.z); zz += m * (r.x * r.x + r.y * r.y); xy -= m * r.x * r.y; xz -= m * r.x * r.z; yz -= m * r.y * r.z; }
		M3 I = {{{xx, xy, xz}, {xy, yy, yz}, {xz, yz, zz}}}; V3 w = mul(inverse(I), L); float e = 0, ep = 0;
		if (len2(wallJ) > 0) {   // the frame takes a head-on blow with its lowest members, which would throw the tail up; a real front spreads it over its whole height
			V3 f = col(mat(fitQ), 0); f.y = 0; f = norm(f); V3 s = cross(v3(0, 1, 0), f); float m = dot(wallM, s), most = T.lever * std::fabs(dot(wallJ, f)), turn = clampf(m, -most, most) - m; if (turn != 0) { V3 dw = mul(inverse(I), s * turn); w += dw; for (int i = 0; i < nn; i++) if (island[i] == 0 && nodeOn[i]) add(V[i], cross(dw, xyz(X[i]) - c)); }
			wallJ = wallM = v3(0, 0, 0);
		} float quiet = clampf(1 - plastic / (20 * dt) / (4e5f * M->strength), 0, 1); lull = quiet > 0.9f ? lull + 20 * dt : 0; float damp = std::min(0.5f, (T.airDamp + 14 * quiet + 45 * clampf((lull - 0.15f) * 3, 0, 1)) * 20 * dt);     // once the metal is at rest only its hinges rub
		for (int i = 0; i < nn; i++) if (nodeOn[i]) { if (island[i] == 0) { V3 u = p + cross(w, xyz(X[i]) - c), d = xyz(V[i]) - u; e += len2(d) * mass[i]; add(V[i], d * -damp); } else ep += len2(xyz(V[i])) * mass[i]; }
		residual = std::sqrt(e / mt); pieces = ep; plasticRate = plastic / (20 * dt); work += plastic; plastic = 0; H.x = c; H.v = p; H.w = w; g = len(p - vPrev) / (20 * dt) / 9.81f; if (g > 9 && (float)W.t - lastHit > 0.22f) { V3 u = norm(p - vPrev), l = tmul(mat(fitQ), u); float s = std::min(len(vPrev), g * 0.55f); lastHit = (float)W.t; hitSpeed = std::max(hitSpeed, s); say(W, EV_HIT, H.x - u * (std::fabs(l.x) * 2.0f + std::fabs(l.y) * 0.6f + std::fabs(l.z) * 0.85f), vPrev, s); } vPrev = p; peakG = std::max(peakG, g); peak = std::max(peak, len(Jsum) / (20 * dt)); force = len(Jsum) / (20 * dt); Jsum = v3(0, 0, 0);
		if (stepNo % 400 == 10) {   // does the shape still change?
			fit(); M3 R = mat(fitQ); double d2 = 0, mm = 0; bool first = shape0.size() != (size_t)nn; if (first) shape0.assign(nn, v3(0, 0, 0));
			for (int i = 0; i < nn; i++) if (island[i] == 0 && nodeOn[i]) { V3 l = tmul(R, xyz(X[i]) - fitC); d2 += mass[i] * std::min(len2(l - shape0[i]), 0.01f); mm += mass[i]; shape0[i] = l; }
			change = first ? 1 : (float)std::sqrt(d2 / mm) / (400 * dt); still = change < 0.12f && plasticRate < 3000 * M->strength ? still + 1 : 0; calm = still * 400 * dt;
			if (still >= 2 && (pieces < 30 || softTime > 7) && softTime > 0.18f) { if (topo) split(W); freeze(); return; }
		}
		if (stepNo % 400 == 10) rebase();
	}
}

void Car::stepRigid(World &W, float dt) {
	stepNo++; if (stepNo % 200 == 0) rebase();
	float sp = len(H.v) + len(H.w) * R0; float sv = 0; for (auto &s : W.shapes) if (s.on && s.kind) sv = std::max(sv, len(s.v) + std::fabs(s.speed) + len(s.w) * std::min(s.radius, 8.0f));
	nearby(W, 0.03f + dt * (sp + sv) * 1.5f);
	M3 R = mat(H.q); eng.x = H.x + mul(R, engL);
	H.f = v3(0, -W.gravity * H.m, 0); H.t = v3(0, 0, 0); float v = len(H.v); if (v > 0.5f) { H.f -= H.v * (0.6f * set.cda * v); H.f += col(R, 1) * (-0.06f * v * v); }
	drive(W, dt); field(W, dt); wheels(W, dt); H.step(dt);
	// does sheet metal touch anything?
	R = mat(H.q); V3 mid = H.x + mul(R, (lo + hi) * 0.5f), half = (hi - lo) * 0.5f; bool must = false; struct Pt { V3 p, n, u; float d; int id; }; static thread_local std::vector<Pt> pts; pts.clear();
	for (auto &nl : near) {
		Shape &s = W.shapes[nl.id]; V3 c = s.c - O; bool in = true;
		if (s.type == Shape::BOX) { V3 l = tmul(s.R, mid - c); for (int k = 0; k < 3 && in; k++) { V3 ax = tmul(R, col(s.R, k)); float e = std::fabs(ax.x) * half.x + std::fabs(ax.y) * half.y + std::fabs(ax.z) * half.z; if (std::fabs(comp(l, k)) > comp(s.h, k) + e + 0.01f) in = false; } }
		if (!in) continue; V3 n; float d;
		for (int i = 0; i < nn; i++) if (island[i] == 0 && nodeOn[i]) { V3 r = mul(R, loc[i]), p = H.x + r; if (!probe(s, c, p, 0.004f, n, d)) continue; V3 u = surfaceVel(s, p - c); float vn = dot(H.v + cross(H.w, r) - u, n); if (vn < -T.thaw || d > 0.03f) must = true; if (pts.size() < 600) pts.push_back({p, n, u, d, nl.id}); }
	}
	if (must) { float best = 0; V3 at = pts.empty() ? H.x : pts[0].p; for (Pt &q : pts) { float vn = -dot(H.at(q.p) - q.u, q.n); if (vn > best) { best = vn; at = q.p; } } if (firstHit < 0) firstHit = (float)W.t; lastHit = (float)W.t; hitSpeed = std::max(hitSpeed, best); say(W, EV_HIT, at, H.v, best); melt(); return; }
	if (!pts.empty()) {
		for (int it = 0; it < 4; it++) for (Pt &q : pts) { V3 r = q.p - H.x, u = H.at(q.p) - q.u; float vn = dot(u, q.n); if (vn >= 0) continue; V3 rn = cross(r, q.n); float w = 1 / H.m + dot(rn, H.invI(rn)), j = -vn / w; V3 t = u - q.n * vn; float tl = len(t); V3 J = q.n * j; if (tl > 1e-4f) J -= t * (std::min(W.shapes[q.id].rub() * j, tl / w * 0.4f) / tl); H.kick(J, q.p); feel(q.id, -J); }
		float deep = 0; V3 n = {0, 0, 0}; for (Pt &q : pts) if (q.d > deep) { deep = q.d; n = q.n; } H.x += n * (std::max(0.0f, deep - 0.004f) * 0.4f);
	}
	fitQ = H.q; g = len(H.v - vPrev) / dt / 9.81f * 0.1f + g * 0.9f; vPrev = H.v; force = 0;
}

void Car::step(World &W, float dt) { if (soft) stepSoft(W, dt); else stepRigid(W, dt); }

float World::pickStep() {
	float h = 1.0e-3f;
	for (Car &c : cars) {
		if (c.asleep) continue; if (c.soft) return T.dt; float sp = len(c.H.v) + 1; bool close = false; V3 m = c.H.x + c.H.v * 1e-3f; float R = c.R0 * 0.5f + 1.2f + sp * 2e-3f; (void)m;
		for (Shape &s : shapes) if (s.on && !(s.type == Shape::BOX && s.h.y < 5 && s.h.x > 100 && s.c.y + s.h.y < c.O.y + c.H.x.y - 0.25f)) { V3 l = tmul(s.R, c.H.x - (s.c - c.O)); float v = len(s.v) + std::fabs(s.speed) + len(s.w) * std::min(s.radius, 8.0f), e = R + v * 2e-3f; if (s.type == Shape::BOX ? (std::fabs(l.x) < s.h.x + e && std::fabs(l.y) < s.h.y + e && std::fabs(l.z) < s.h.z + e) : true) { close = true; sp = std::max(sp, sp + v); } }
		for (Car &o : cars) if (&o != &c) { V3 d = c.H.x - (o.H.x + (o.O - c.O)); float v = sp + len(o.H.v); if (len(d) < c.R0 + o.R0 + v * 2e-3f) { close = true; sp = std::max(sp, v); } }
		if (close) h = std::min(h, clampf(0.012f / sp, T.dt, 5e-4f));
	}
	return h;
}

void World::tick(float h) {
	for (Shape &s : shapes) if (s.kind && s.on) { s.c = s.c + s.v * h; if (len2(s.w) > 0) { M3 R = mat(turn(qid(), s.w, h)); s.R = mul(R, s.R); } }
	for (Shape &s : shapes) s.J = v3(0, 0, 0);
	if (cars.size() > 1) {
		float v = 0; bool any = false; for (Car &c : cars) { v = std::max(v, len(c.H.v) + len(c.H.w) * 1.5f); any |= c.soft; } if (!any || beat++ % 12 == 0) meet(0.02f + (any ? 12 : 1) * h * 2.2f * v); between(h);
	}
	for (Car &c : cars) if (!c.asleep) { c.pushed.assign(shapes.size(), v3(0, 0, 0)); c.pushWork.assign(shapes.size(), 0); if (c.soft) softSteps++; }
	int melted = 0; for (Car &c : cars) melted += c.soft && !c.asleep; solo = melted == 1; if (melted && crew && !crew->up) crew->wake();
	if (melted > 1 && crew) { struct Job { World *w; float h; std::vector<int> id; }; static thread_local Job j; j.w = this; j.h = h; j.id.clear(); for (Car &c : cars) if (!c.asleep) { if (c.soft) j.id.push_back(c.index); else c.step(*this, h); } crew->run((int)j.id.size(), [](void *a, int k) { Job *q = (Job *)a; q->w->cars[q->id[k]].step(*q->w, q->h); }, &j); }
	else for (Car &c : cars) if (!c.asleep) c.step(*this, h);
	for (Car &c : cars) if (c.ctl.carry != 0 && !c.asleep) c.slide(c.ctl.carry * h);
	gather();
	for (Shape &s : shapes) {
		float j = len(s.J); s.touch = j > 0 ? s.touch * (1 - h * 200) + j * 200 : s.touch * (1 - h * 200); s.peak = std::max(s.peak, s.touch);
		if (s.kind == Shape::SLIDER && s.on) {
			float p = dot(s.J, s.axis) / s.m; s.speed += p;
			if (s.hold < 0) { float lim = -s.hold / s.m * h; s.speed += clampf(s.holdRate - s.speed, -lim, lim); }       // a drive: holdRate is the speed it wants
			else if (s.hold > 0) { float lim = (s.hold + s.holdRate * std::max(0.0f, s.travel)) / s.m * h; s.speed -= clampf(s.speed, -lim, lim); }
			if (s.travel >= s.maxTravel && s.speed > 0) s.speed = 0; float to = s.travel + s.speed * h; if (to < s.minTravel) { to = s.minTravel; s.speed = std::max(0.0f, s.speed); } s.c = s.c + s.axis * (to - s.travel); s.travel = to;
			if (s.travel > s.gone) { s.on = false; if (events.size() < 400) events.push_back({EV_WALL, (float)t, v3((float)s.c.x, (float)s.c.y, (float)s.c.z), s.axis * s.speed, s.m, (int)(&s - &shapes[0])}); }
		}
	}
	t += h; steps++;
}

void World::advance(float dt, float budget, float &done) {
	auto t0 = std::chrono::steady_clock::now(); done = 0; int n = 0; 
	{ int k = std::min(threads, std::max(1, (int)std::thread::hardware_concurrency() - 1)) - 1; if (k > 0) { if (!crew) crew = std::make_shared<::Crew>(); crew->start(k); } else crew.reset(); }
	while (done < dt - 1e-7f) { float h = std::min(pickStep(), dt - done); h = std::max(h, 2e-5f); tick(h); done += h; if (budget > 0 && (++n & 7) == 0 && std::chrono::duration<float>(std::chrono::steady_clock::now() - t0).count() > budget) break; }
	if (crew && crew->up) crew->rest();
}
}   // namespace crash
