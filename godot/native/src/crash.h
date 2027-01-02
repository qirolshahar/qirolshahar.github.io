// Live crash solver of the test range: a car is a net of sheet-metal triangles on a frame of beams, with the
// engine and the wheels as rigid bodies. Everything yields, folds, tears and breaks while the game runs.
#pragma once
#include "vec.h"
#include <memory>
#include <thread>

struct Crew;
namespace crash {

enum BeamType : uint8_t { B_RAIL = 0, B_CRASHBOX, B_FRAME, B_PILLAR, B_LIGHT, B_WELD, B_HINGE, B_LATCH, B_CLIP, B_SEAM, B_BOND, B_TYPES };
enum Group : uint8_t { G_SHELL = 0, G_FRONT, G_WING_L, G_WING_R, G_BONNET, G_DOOR_L, G_DOOR_R, G_REAR, G_SCREEN, G_GLASS_L, G_GLASS_R, G_BACKLIGHT, G_SPOILER, G_BOOT, G_ROOF, G_SIDEGLASS, G_COUNT };

struct BeamLaw { float k, fc, ft, eb, hard, pack; };   // stiffness N/m, yield in compression / tension N, break strain, hardening, stack-up (share of the length left)
struct RodLaw { float k, m, soft; };                   // bending: stiffness N m/rad, plastic moment N m, share of it left once folded
struct SheetLaw { float k, fy, eb, kb, my; };          // sheet edge: N/m, N per edge, break strain; hinge: N m/rad, N m per edge

struct Tune {
	BeamLaw beam[B_TYPES]; RodLaw rod[B_TYPES]; SheetLaw sheet[G_COUNT];
	float dt = 1.0e-4f, damp = 0.12f, bendDamp = 0.05f, airDamp = 0.6f, skin = 0.05f, engineGap = 0.07f;
	float susX = 52e3f, susZ = 38e3f, susT = 3000.0f, susBreak = 0.17f, susGone = 0.34f;    // N, N, N m; m the joints give before they part; m the wheel may be pushed from its place in the car
	float stiff = 1.0f, crumple = 0.42f, floor = 0.3f; int fold = 6, off = 0;
	float post = 0.50f;    // rad: a roof post bent further than this in a fast hit comes off
	float lever = 0.08f;   // m: how far below its centre of mass a wall may push a car that runs into it head-on: a chosen value, about half a metre above the road
	float thaw = 1.1f;     // m/s: a slower touch does not bend sheet metal
	Tune();
};
extern Tune T;

struct Beam { int a, b; uint8_t type; float scale; };
struct Rod { int a, b, c; uint8_t type; float scale; };
struct Model {
	int id = 0, nn = 0, ns = 0, nt = 0;
	float mass = 0, length = 0, roof = 0, width = 0, strength = 1;
	std::vector<V3> pos; std::vector<float> m;
	std::vector<int> tri; std::vector<uint8_t> grp;
	std::vector<Beam> beams; std::vector<Rod> rods;
	std::vector<int> cabin;
	V3 engC, engH; float engM = 0; std::vector<int> mounts;
	V3 whC[4]; float whR[4], whW[4], whM[4]; std::vector<int> anchor[4];   // FL FR RL RR
	bool load(const float *f, int nf, const int *i, int ni);
};

struct Shape {   // an obstacle in the world
	enum Type { BOX = 0, CYL, LOOP, STAIRS };
	enum Kind { FIXED = 0, DRIVEN, SLIDER };
	int type = BOX, kind = FIXED;
	D3 c; M3 R; V3 h; V3 v{0, 0, 0}, w{0, 0, 0}, belt{0, 0, 0}; float mu = 0.5f;
	V3 axis{1, 0, 0}; float m = 1, hold = 0, holdRate = 0, travel = 0, maxTravel = 1e9f, minTravel = -1e9f, speed = 0, push = 0, gone = 1e9f;   // slider
	bool on = true; V3 J{0, 0, 0}; float touch = 0, peak = 0, work = 0; float radius = 0;
	float rub() const { return mu > 0.6f ? 0.45f : mu; }      // steel on asphalt slides better than rubber does
};
struct Local { V3 c; const Shape *s; int id; };

struct Rigid {
	V3 x{0, 0, 0}, v{0, 0, 0}, w{0, 0, 0}; Q q = qid(); float m = 1; V3 I{1, 1, 1}; V3 f{0, 0, 0}, t{0, 0, 0};
	void force(V3 F, V3 at) { f += F; t += cross(at - x, F); }
	V3 at(V3 p) const { return v + cross(w, p - x); }
	V3 invI(V3 L) const { M3 R = mat(q); V3 l = tmul(R, L); return mul(R, v3(l.x / I.x, l.y / I.y, l.z / I.z)); }
	void kick(V3 J, V3 p) { v += J * (1.0f / m); w += invI(cross(p - x, J)); }
	void step(float dt) { push(dt); move(dt); }
	void move(float dt) { x += v * dt; q = turn(q, w, dt); }
	void push(float dt) {
		M3 R = mat(q); V3 wl = tmul(R, w), Lw = mul(R, v3(wl.x * I.x, wl.y * I.y, wl.z * I.z)); V3 l = tmul(R, Lw + t * dt);
		w = mul(R, v3(l.x / I.x, l.y / I.y, l.z / I.z)); v += f * (dt / m); f = t = v3(0, 0, 0);
	}
};
struct Hit { V3 n, p, vs; float d; int id; float mu; };

struct Wheel {
	Rigid b; float r = 0.3f, hw = 0.1f, spinI = 1; bool on = true, flat = false; float turn = 0;          // rolling angle, for display
	V3 off{0, 0, 0}, slack{0, 0, 0}; Q aim = qid();     // seat in the anchor frame, plastic offset, axle direction
	float travel = 0, steer = 0, load = 0, slip = 0, slipA = 0, torque = 0, brake = 0, press = 0; bool ground = false; V3 at{0, 0, 0}; int surf = -1;
	float crushed = 0; V3 dent{0, -1, 0};      // m, rim folded in, and from which side (wheel axes)
	bool both = false;                         // squeezed flat from two sides, as under a press
	Q aq = qid(); V3 ac{0, 0, 0}; float rest = 3700, k = 34e3f, c = 3e3f, kt = 2.2e5f, burst = 0;   // anchor nodes: turn and rest centre; static load, spring, damper, tyre
	bool front = false, driven = false; float shock = 0, squeeze = 0, sturdy = 1, loose = 0, moved = 0, camber = 0, sore = 0, torn = 0, fall = 0;    // fall: m/s it came down with, a loose wheel does not leave faster; squeeze: sheet metal pressing on it, N; loose: s since it came off
};
struct Anchor { V3 c, v, w; M3 R, Iinv; float M; };

struct Controls { float gas = 0, brake = 0, steer = 0, hand = 0, boost = 0, carry = 0; };      // carry: m/s the whole car is moved along z (the ring winds sideways)
struct Setup { float power = 100e3f, top = 60, mu = 1, cda = 0.7f, rocket = 0; int drive = 0; };   // drive 0 front 1 rear 2 all

struct Event { int kind; float t; V3 p; V3 v; float s; int car; };   // 1 hit, 2 part broke, 3 glass, 4 wheel off, 5 obstacle broke, 6 tyre burst, 7 engine loose, 8 scrape
enum { EV_HIT = 1, EV_BREAK, EV_GLASS, EV_WHEEL, EV_WALL, EV_TYRE, EV_ENGINE, EV_SCRAPE };

struct World;
struct Car {
	const Model *M = nullptr; int index = 0, seed = 0; D3 O{0, 0, 0};
	int nn = 0, ns = 0;
	std::vector<N4> X, V, F; std::vector<float> mass; std::vector<uint8_t> nodeOn; std::vector<int> island;
	// beams and sheet edges, struct of arrays
	int ne = 0; std::vector<int> ea, eb; std::vector<float> eL, e0, ek, ec, efc, eft, ebr, eh, epk, ew, ei; std::vector<uint8_t> eOn, eType, eGrp; std::vector<int> eT, hT;
	int nh = 0; std::vector<int> ha, hb, hc, hd, hEdge; std::vector<float> h0, hk, hm, hA; std::vector<uint8_t> hOn;
	int nr = 0; std::vector<int> ra, rb, rc; std::vector<float> r0, rk, rm, rs, rw, rwp, rq; std::vector<uint8_t> rOn, rType, top; int posts = 0, postsTorn = 0; bool roofOff = false;
	std::vector<uint8_t> triOn; std::vector<int> triE, pane; std::vector<float> tmp; std::vector<int> paneHurt; std::vector<uint8_t> paneOn;
	Rigid eng; V3 engS{1, 1, 1}; float engTop = 0, engLow = 0, engSqueeze = 0;      // what a press leaves of the block, and the force between its top and its foot, N
	V3 engHalf() const { return v3(M->engH.x * engS.x, M->engH.y * engS.y, M->engH.z * engS.z); }
	bool engOn = true, engDead = false; std::vector<V3> mountE; std::vector<V3> mountO; std::vector<uint8_t> mountOn;
	Wheel wh[4];
	Rigid H; std::vector<V3> loc, shape0; float change = 1; int still = 0; bool soft = false, asleep = false; float calm = 0, lull = 0, softTime = 0, plastic = 0, plasticRate = 0; int stepNo = 0;
	std::vector<Local> near; std::vector<std::vector<int>> cand;
	std::vector<int> pairA, pairB; std::vector<float> pairD; std::vector<int> cellHead, cellNext, cellFill, cellId, engN, whN[4]; std::vector<float> cellX;
	std::vector<uint8_t> moved, inEng, isPane;
	V3 lo, hi; float R0 = 3;
	Setup set; Controls ctl; float steer = 0, rpm = 0, gearRatio = 0; bool reverse = false; float driveT = 0, drift = 0, grip_ = 1, aimYaw = 0, lastHit = -9; bool aimed = false;
	float force = 0, peak = 0, g = 0, peakG = 0, work = 0; V3 Jsum{0, 0, 0}, vPrev{0, 0, 0}, wallJ{0, 0, 0}, wallM{0, 0, 0}; bool topo = false; float firstHit = -1, hitSpeed = 0, fastest = 0; int brokenBeams = 0; bool glassGone[G_COUNT] = {}; float glassCrack[G_COUNT] = {}; int glassEdges[G_COUNT] = {};
	V3 engL{0, 0, 0}; Q engQ = qid(); Q fitQ = qid(); V3 fitC{0, 0, 0}; std::vector<uint8_t> hullNear; float pieces = 0, residual = 0; int islands = 1; V3 cabRest{0, 0, 0}; float cabM = 0; float doorOpen = 0; int partsOff = 0;

	std::vector<V3> pushed; std::vector<float> pushWork; std::vector<struct Event> said; std::vector<float> h0r; std::vector<Q> nq; V3 seatC{0, 0, 0}; float payload = 0;   // reactions on the obstacles; turned nodes for the display; the car frame's origin in hull axes
	V3 boxA{0, 0, 0}, boxB{0, 0, 0};      // bounds of the nodes, soft or not
	void build(const Model &m, D3 at, float yaw, float vx);
	void rebase();
	void melt();                         // rigid to soft
	void freeze();                       // soft to rigid
	void hullInertia();
	void step(World &W, float dt);
	void stepSoft(World &W, float dt);
	void stepRigid(World &W, float dt);
	std::vector<N4> G[3]; void members(World &W, bool alone); void edges(int from, int to, N4 *f, float &flowed); void edges8(int from, int to, N4 *f, float &flowed); void hinges(int from, int to, int every, N4 *f, float &flowed); void rods(int from, int to, N4 *f, float &flowed);
	void breaks(World &W); void split(World &W); void nearby(World &W, float reach); void pairs(); void selfContact(float dt);
	void nodeShapes(World &W, float dt); void rigidShapes(World &W, Rigid &b, V3 half, float gap, float dt); void nodeBodies(World &W, float dt); void bodiesNear(float dt);
	void wheelOff(World &W, int k); void wheels(World &W, float dt); void drive(World &W, float dt); void anchorOf(int k, Anchor &A); void anchorForce(int k, const Anchor &A, V3 F, V3 at, V3 tq);
	void depths(const float *p, float out[4]) const;      // of nodes() places: front, rear, side (left below zero), top, m
	void fit(); void state(std::vector<float> &out); void nodes(float *pos, float *turn); void field(World &W, float dt); void bounds(); void feel(int id, V3 J, float work = 0) { pushed[id] += J; pushWork[id] += work; }
	bool tall(const Shape &s) const { return s.kind == Shape::FIXED && (s.type == Shape::BOX || s.type == Shape::CYL) && s.R.r[1].y > 0.95f && (float)(s.c.y - O.y) + s.h.y > H.x.y + 0.25f; }      // a wall or a post, not a kerb
	void push(V3 J, V3 p) { wallJ += J; wallM += cross(p - H.x, J); }
	void say(const World &W, int kind, V3 p, V3 v, float s);
	V3 place(int i) const { return soft || island[i] ? xyz(X[i]) : H.x + mul(mat(H.q), loc[i]); }
	V3 com() const { return H.x; }
	V3 frameV() const;
	void slide(float d) { H.x.z += d; eng.x.z += d; for (Wheel &w : wh) if (w.on) w.b.x.z += d; if (soft) for (int i = 0; i < nn; i++) if (island[i] == 0) X[i].z += d; }
};
struct Field { int kind = 0; float a = 0, b = 0, c = 0, d = 0, e = 0; };    // 1 wave (front x, speed, height), 2 whirl (x, z, wind speed, radius), 3 magnet (x, z, height, force), 5 a row of magnets (first x, apart, height, kN, off)
struct Touch { int a, b; std::vector<int> i, j, wa[5], wb[5]; };          // two cars close to each other: pairs of nodes, and nodes near the other one's wheels and engine
struct World {
	static constexpr int LANES = 4; std::shared_ptr<::Crew> crew; int threads = 3, best = 2, laneBeat = 0; float took[LANES] = {}; bool solo = false; int lanesNow(bool fold); void lanesTook(int lanes, bool fold, float s);      // threads that share the body of one car
	std::vector<Shape> shapes; std::vector<Car> cars; std::vector<Event> events; float gravity = 9.80665f; double t = 0; Field field;
	float steps = 0; int softSteps = 0, seed = 0; std::vector<Touch> touches; int beat = 0;
	void advance(float dt, float budget, float &done);
	void tick(float h);
	float pickStep();
	void meet(float reach); void between(float dt); void gather();
};
V3 surfaceVel(const Shape &s, V3 at);
bool probe(const Shape &s, V3 c, V3 p, float r, V3 &n, float &d);
bool wheelHit(const Shape &s, V3 c, V3 x, V3 axle, float r, float hw, Hit *out, int &count);

}   // namespace crash
