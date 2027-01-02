// Bench of the crash solver outside the game. rig NET.dat CASE speed_kmh seconds OUT [key=value ...]
#include "crash.h"
#include <cstdio>
#include <cstdlib>
#include <string>
#include <chrono>
using namespace crash;
static bool readNet(const char *p, Model &m) {
	FILE *f = fopen(p, "rb"); if (!f) return false; char h[4]; uint32_t v[3]; if (fread(h, 1, 4, f) != 4 || fread(v, 4, 3, f) != 3) return false; std::vector<float> a(v[1]); std::vector<int> b(v[2]);
	bool ok = fread(a.data(), 4, v[1], f) == v[1] && fread(b.data(), 4, v[2], f) == v[2]; fclose(f); return ok && m.load(a.data(), (int)v[1], b.data(), (int)v[2]);
}
static Shape box(double x, double y, double z, float hx, float hy, float hz, float mu = 0.5f, float yaw = 0) { Shape s; s.type = Shape::BOX; s.c = {x, y, z}; s.R = mat(rotv(v3(0, yaw, 0))); s.h = v3(hx, hy, hz); s.mu = mu; s.radius = len(s.h); return s; }
static float pitchOf(Car &C, const Model &m) { V3 a{0,0,0}, b{0,0,0}; int n = 0; M3 R = mat(C.H.q); auto at = [&](int i) { return C.soft || C.island[i] ? xyz(C.X[i]) : C.H.x + mul(R, C.loc[i]); }; for (int i = 0; i < m.nn; i++) if (m.pos[i].x < 0) { a = a + m.pos[i]; b = b + at(i); n++; } a = a * (1.0f / n); b = b * (1.0f / n); float c = 0, d = 0; for (int i = 0; i < m.nn; i++) if (m.pos[i].x < 0) { V3 p = m.pos[i] - a, q = at(i) - b; c += p.x * q.y - p.y * q.x; d += p.x * q.x + p.y * q.y; } return -std::atan2(c, d) * 57.3f; }
int main(int n, char **a) {
	if (n < 6) return 1; static Model m; if (!readNet(a[1], m)) { puts("no net"); return 1; }
	float wallMu = 0.25f; int script = 0; for (int i = 6; i < n; i++) if (!strncmp(a[i], "script=", 7)) script = atoi(a[i] + 7); for (int i = 6; i < n; i++) if (!strncmp(a[i], "mu=", 3)) wallMu = (float)atof(a[i] + 3);
	std::string c = a[2]; float v = (float)atof(a[3]) / 3.6f, T1 = (float)atof(a[4]); World W; float fps = 60, gas = 0, st = 0; int driveType = 1; bool ng = false; float power = 210e3f; int grab = 2;
	for (int i = 6; i < n; i++) { std::string s = a[i]; size_t e = s.find('='); std::string k = s.substr(0, e); float x = (float)atof(s.c_str() + e + 1);
		if (k == "dt") T.dt = x; else if (k == "threads") W.threads = (int)x; else if (k == "post") T.post = x; else if (k == "lever") T.lever = x; else if (k == "ng") ng = x > 0; else if (k == "damp") T.damp = x; else if (k == "fps") fps = x; else if (k == "gas") gas = x; else if (k == "steer") st = x; else if (k == "grab") grab = (int)x; else if (k == "air") T.airDamp = x; else if (k == "bend") T.bendDamp = x; else if (k == "skin") T.skin = x; else if (k == "crumple") T.crumple = x; else if (k == "rail") { for (int q : {B_RAIL, B_CRASHBOX}) { T.beam[q].fc *= x; T.beam[q].ft *= x; T.rod[q].m *= x; } } else if (k == "off") T.off = (int)x; else if (k == "stiff") T.stiff = x; else if (k == "drivetype") driveType = (int)x; else if (k == "power") power = x; else if (k == "floor") T.floor = x; else if (k == "door") { T.beam[B_HINGE].fc = x; T.beam[B_LATCH].fc = x; } else if (k == "pil") { T.beam[B_PILLAR].fc *= x; T.beam[B_PILLAR].ft *= x; T.rod[B_PILLAR].m *= x; } else if (k == "rodf") T.rod[B_FRAME].m *= x; else if (k == "nfold") T.fold = (int)x;
		else if (k == "sheet") for (auto &q : T.sheet) q.fy *= x; else if (k == "fold") for (auto &q : T.sheet) q.my *= x; else if (k == "frame") { for (auto &q : T.beam) { q.fc *= x; q.ft *= x; } for (auto &q : T.rod) q.m *= x; } }
	W.shapes.push_back(box(500, -1, 0, 1000, 1, c == "drive" ? 300.0f : 12.0f, 1.0f)); W.cars.resize(1); W.cars.reserve(2); Car &C = W.cars[0]; D3 at = {0, 0, 0}; float yaw = 0;
	float L = m.length; double wx = 32;
	if (c == "wall") { W.shapes.push_back(box(wx + 1, 2.5, 0, 1, 2.5f, 6, wallMu)); at.x = wx - L / 2 - 0.4; }
	else if (c == "offset") { W.shapes.push_back(box(wx + 1, 2.5, -6 + 0.10 * m.width, 1, 2.5f, 6, 0.4f)); at.x = wx - L / 2 - 0.4; }
	else if (c == "pole") { Shape s = box(wx, 2.5, 0, 0.15f, 2.5f, 0.15f, 0.4f); s.type = Shape::CYL; W.shapes.push_back(s); at.x = wx - L / 2 - 0.4; }
	else if (c == "side") { Shape s = box(0, 0.75, -2.3, 0.9f, 0.45f, 0.4f, 0.3f); s.kind = Shape::SLIDER; s.axis = v3(0, 0, 1); s.m = 1500; s.speed = v; s.radius = 0; s.h = v3(0.85f, 0.42f, 0.4f); s.c.z = -m.width / 2 - 0.45; W.shapes.push_back(s); v = 0; }
	else if (c == "sidepole") { Shape s = box(0.1, 2.5, 0, 0.13f, 2.5f, 0.13f, 0.4f); s.type = Shape::CYL; W.shapes.push_back(s); at.z = -m.width / 2 - 0.2; }
	else if (c == "slab") { W.shapes.push_back(box(0, 2.5, 6 + m.width / 2 + 0.3, 12, 2.5f, 6, 0.4f)); }
	else if (c == "corner") { W.shapes.push_back(box(wx, 2.5, 0, 0.5f, 2.5f, 8, 0.4f, 0.7853982f)); at.x = wx - L / 2 - 1.6; }
	else if (c == "press") { Shape s = box(0, m.roof + 0.35, 0, 3.2f, 0.3f, 1.8f, 0.4f); s.kind = Shape::SLIDER; s.axis = v3(0, -1, 0); s.m = 4000; s.speed = v; s.hold = -2.6e6f; s.holdRate = v; s.maxTravel = m.roof - 0.35f; W.shapes.push_back(s); v = 0; }
	else if (c == "drop") { at.y = 0.3; }
	else if (c == "roof") { at.y = m.roof + 0.05; }
	else if (c == "drive") {}
	else if (c == "free") { at.y = 50; W.gravity = 0; }
	else if (c == "wave" || c == "whirl" || c == "magnet" || c == "rocket" || c == "ice" || c == "train") {}
	C.build(m, at, yaw, (c == "drop" || c == "roof" || c == "sidepole" || c == "slab") ? 0 : v);
	if (c == "drop") C.H.v = v3(0, -v, 0); if (c == "sidepole" || c == "slab") C.H.v = v3(0, 0, v); if (c == "roof") { C.H.v = v3(0, -v, 0); Q q = rotv(v3(3.14159f, 0, 0)); C.H.x = mul(mat(q), C.H.x); for (int k = 0; k < 4; k++) { C.wh[k].b.x = mul(mat(q), C.wh[k].b.x); C.wh[k].b.q = q; } C.H.q = q; }
	for (int k = 0; k < 4; k++) C.wh[k].b.v = C.H.v; C.eng.v = C.H.v; C.set.drive = driveType; C.set.power = power; C.set.top = 70; C.ctl.gas = gas; C.ctl.steer = st; C.vPrev = C.H.v;
	if (c == "free") { C.melt(); for (int i = 0; i < m.nn; i++) add(C.V[i], v3((rand() % 2001 - 1000) * 1e-3f, (rand() % 2001 - 1000) * 1e-3f, (rand() % 2001 - 1000) * 1e-3f)); }
	if (c == "wave") W.field = {1, -40, v, 9, 0, 0}; if (c == "whirl") W.field = {2, 15, 0, v, 12, 0}; if (c == "magnet") W.field = {3, 0, 0, 7, 30, 1};
	if (c == "wave" || c == "whirl" || c == "magnet" || c == "rocket") { for (Car &q : W.cars) { q.H.v = v3(0, 0, 0); q.eng.v = v3(0, 0, 0); for (Wheel &w : q.wh) { w.b.v = v3(0, 0, 0); w.b.w = v3(0, 0, 0); } } if (c == "magnet") W.shapes.push_back(box(0, 7.5, 0, 3, 0.5f, 3, 0.6f)); if (c == "rocket") { C.set.rocket = 30; C.set.top = v; C.ctl.gas = 1; } }
	if (c == "duel" || c == "tbone" || c == "tail") { W.cars.emplace_back(); Car &B = W.cars[1]; B.index = 1; double gap = m.length + 0.6; W.cars[0].build(m, {0, 0, 0}, 0, v); if (c == "duel") B.build(m, {gap, 0, 0.35}, 3.14159265f, v); else if (c == "tbone") B.build(m, {m.length / 2 + m.width / 2 + 0.3, 0, 0.0}, 1.5707963f, 0); else B.build(m, {gap, 0, 0.1}, 0, 0); }
	FILE *o = fopen(a[5], "wb"); int nn = m.nn, nt = m.nt, frames = 0; fwrite(&nn, 4, 1, o); fwrite(&nt, 4, 1, o);
	if (ng) { W.shapes[0].on = false; W.gravity = 0; } auto t0 = std::chrono::steady_clock::now(); int F = (int)(T1 * fps + 0.5f); double soft = 0; float E0 = 0.5f * m.mass * len2(C.H.v) + (c == "side" ? 0.5f * 1500 * W.shapes[1].speed * W.shapes[1].speed : 0);
	for (int f = 0; f <= F; f++) {
		if (f % grab == 0) {
			std::vector<float> p(3 * nn); M3 R = mat(C.H.q); for (int i = 0; i < nn; i++) { V3 x = C.soft || C.island[i] ? xyz(C.X[i]) : C.H.x + mul(R, C.loc[i]); p[3 * i] = (float)(C.O.x + x.x); p[3 * i + 1] = (float)(C.O.y + x.y); p[3 * i + 2] = (float)(C.O.z + x.z); }
			float w[32] = {0}; for (int k = 0; k < 4; k++) { V3 x = C.wh[k].b.x, ax = col(mat(C.wh[k].b.q), 2); w[7 * k] = (float)(C.O.x + x.x); w[7 * k + 1] = (float)(C.O.y + x.y); w[7 * k + 2] = (float)(C.O.z + x.z); w[7 * k + 3] = ax.x; w[7 * k + 4] = ax.y; w[7 * k + 5] = ax.z; w[7 * k + 6] = C.wh[k].r; }
			fwrite(p.data(), 4, 3 * nn, o); fwrite(C.triOn.data(), 1, nt, o); fwrite(w, 4, 32, o); frames++;
		}
		if (f % (int)std::max(1.0f, fps / 20) == 0 || (C.soft && f % grab == 0 && fps > 100)) { V3 fv = C.frameV(); if (c == "press") { Shape &z = W.shapes.back(); printf("PRESS t %.2f plate %.3f touch %.0f kN eng %.0f kN scale %.2f %.2f %.2f |", W.t, z.c.y - z.h.y, z.touch * 1e-3, C.engSqueeze * 1e-3, C.engS.x, C.engS.y, C.engS.z); for (int k = 0; k < 4; k++) printf(" y %.2f load %.0f d %.3f %s%s |", C.wh[k].b.x.y, C.wh[k].load * 1e-3, C.wh[k].crushed, C.wh[k].on ? "on" : "OFF", C.wh[k].flat ? (C.wh[k].both ? "F" : "f") : ""); printf("\n"); }
		printf("t %.3f %s v %.2f %.2f %.2f g %.0f F %.0f kN res %.2f plast %.0f W %.1f kJ isl %d broken %d wheels %d%d%d%d pairs %d calm %.2f chg %.2f y %.2f x %.2f%s\n", W.t, C.soft ? "soft" : "rigid", fv.x, fv.y, fv.z, C.g, C.force / 1e3f, C.residual, C.plasticRate / 1e3f, C.work / 1e3f, C.islands, C.brokenBeams, C.wh[0].on, C.wh[1].on, C.wh[2].on, C.wh[3].on, (int)C.pairA.size(), C.calm, C.change, C.O.y + C.H.x.y, C.O.x + C.H.x.x, c == "wall" ? (" pitch " + std::to_string(pitchOf(C, m))).c_str() : c == "drive" ? (" z " + std::to_string(C.O.z + C.H.x.z) + " yaw " + std::to_string(std::atan2(-mat(C.H.q).r[2].x, mat(C.H.q).r[0].x) * 57.3f) + " wy " + std::to_string(C.H.w.y) + " slip " + std::to_string(C.wh[2].slip) + " " + std::to_string(C.wh[2].slipA) + " steer " + std::to_string(C.steer)).c_str() : c == "side" ? (" ram " + std::to_string(W.shapes[1].speed) + " " + std::to_string(W.shapes[1].travel)).c_str() : ""); }
		if (c == "drive" && script > 0) { float t = (float)W.t; Controls q; q.gas = t < 6 ? 1.0f : (t < 11 ? 0.7f : 0.0f); if (t > 6 && t < 9.5f) q.steer = script == 1 ? 1.0f : -1.0f; if (script == 2 && t > 6.3f && t < 7.0f) q.hand = 1; if (script == 3) { q.steer = t > 6 ? ((int)((t - 6) / 1.2f) % 2 ? -1.0f : 1.0f) : 0; q.gas = 1; } if (t > 11) q.brake = 1; C.ctl = q; }
		float done; int s0 = W.softSteps; auto t1 = std::chrono::steady_clock::now(); if (W.field.kind == 1) W.field.a += W.field.b / fps; W.advance(1 / fps, 0, done); if (W.cars.size() > 1 && f % 6 == 0) { Car &B = W.cars[1]; V3 u = B.frameV(); printf("   other %s v %.2f %.2f %.2f W %.1f kJ broken %d wheels %d%d%d%d y %.2f x %.2f\n", B.soft ? "soft" : "rigid", u.x, u.y, u.z, B.work / 1e3f, B.brokenBeams, B.wh[0].on, B.wh[1].on, B.wh[2].on, B.wh[3].on, B.O.y + B.H.x.y, B.O.x + B.H.x.x); } if (W.softSteps > s0) soft += std::chrono::duration<double>(std::chrono::steady_clock::now() - t1).count();
	}
	{ printf("posts %d torn %d roof off %d; pillars:", C.posts, C.postsTorn, C.roofOff); for (int e = 0; e < C.ne; e++) if (C.eType[e] == B_PILLAR) { V3 q = (m.pos[C.ea[e]] + m.pos[C.eb[e]]) * 0.5f; printf(" [%.1f %.2f %.1f w%.2f s%.2f%s]", q.x, q.y, q.z, C.ew[e], C.eL[e] / C.e0[e] - 1, C.eOn[e] ? "" : " CUT"); } printf("\npillar rods:"); for (int i = 0; i < C.nr; i++) { bool pl = false; for (const Rod &r : m.rods) if (r.type == B_PILLAR && r.a == C.ra[i] && r.b == C.rb[i] && r.c == C.rc[i]) pl = true; if (pl) { V3 q = m.pos[C.rb[i]]; printf(" [%.1f %.2f %.1f w%.2f]", q.x, q.y, q.z, C.rw[i]); } } puts(""); }
	double el = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count(); fclose(o);
	printf("frames %d nn %d ne %d nh %d nr %d wall %.2fs soft steps %d %.1f us/step peak %.0f kN peakG %.0f E0 %.0f kJ work %.0f kJ events %d\n", frames, nn, C.ne, C.nh, C.nr, el, W.softSteps, soft / std::max(1, W.softSteps) * 1e6, C.peak / 1e3f, C.peakG, E0 / 1e3f, C.work / 1e3f, (int)W.events.size());
	printf("lanes best %d took us", W.best); for (float q : W.took) printf(" %.1f", q * 1e6f); puts("");
	printf("WHEELS"); for (int k = 0; k < 4; k++) { Wheel &w = C.wh[k]; V3 d = w.b.v - C.frameV(); printf(" | %s%s rim %.0f arm %.0f tilt %.0f v %.1f far %.1f mv %.2f tn %.3f", w.on ? "on" : "OFF", w.flat ? " flat" : "", w.crushed * 100, len(w.slack) * 100, 57.3f * std::acos(clampf(std::fabs(w.aim.w), 0, 1)) * 2, len(d), len(w.b.x - C.H.x), w.moved, w.torn); } puts("");
	int big = 0; for (auto &e : W.events) if (big++ < 14) printf("  ev %d t %.3f p %.2f %.2f %.2f s %.1f\n", e.kind, e.t, e.p.x, e.p.y, e.p.z, e.s);
	return 0;
}
