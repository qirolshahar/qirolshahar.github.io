// The solver as a class of the game engine: CrashSolver.run(op, floats, ints) -> floats. Plain C interface of
// GDExtension, no other library.
#include "crash.h"
#include "bind.h"
#include "gdextension_interface.h"
#include <memory>
#include <mutex>

using namespace crash;
namespace {
enum Op { VERSION = 0, MODEL, CLEAR, CAR, SHAPE, SHAPE_SET, FIELD, CONTROL, STEP, NODES, MESH, TIE, INDEX, ATTR, REST, STATE, LIMITS };
const float API = 6;
std::vector<std::unique_ptr<Model>> models; std::vector<std::unique_ptr<Binder>> binders; std::mutex gate;      // nets are shared by all worlds and never change

struct Solver { void *object = nullptr; World W; Refined ref; };

inline uint16_t half(float v) {
	uint32_t f; std::memcpy(&f, &v, 4); uint32_t s = (f >> 16) & 0x8000u; int e = (int)((f >> 23) & 255) - 112; uint32_t m = f & 0x7fffffu;
	if (e >= 31) return (uint16_t)(s | 0x7bffu); if (e <= 0) { if (e < -10) return (uint16_t)s; m |= 0x800000u; int k = 14 - e; return (uint16_t)(s | ((m + (1u << (k - 1))) >> k)); }
	uint32_t h = s | ((uint32_t)e << 10) | (m >> 13); if ((m & 0x1000u) && (h & 0x7fffu) < 0x7bffu) h++; return (uint16_t)h;
}
inline float bits(int v) { float f; std::memcpy(&f, &v, 4); return f; }

void stateOf(World &W, float done, std::vector<float> &o) {
	o.assign(16, 0); o[0] = done; o[1] = (float)W.t; o[2] = (float)W.cars.size(); int moving = 0, soft = 0; std::vector<float> c;
	for (Car &q : W.cars) { q.state(c); o.insert(o.end(), c.begin(), c.end()); soft += q.soft; }
	for (size_t i = 0; i < W.shapes.size(); i++) { Shape &s = W.shapes[i]; if (s.kind == Shape::FIXED) continue; moving++; Q r = quat(s.R); for (float x : {(float)i, (float)s.c.x, (float)s.c.y, (float)s.c.z, r.x, r.y, r.z, r.w, (float)s.on, s.speed, s.travel, s.touch}) o.push_back(x); }
	for (Event &e : W.events) for (float x : {(float)e.kind, e.t, e.p.x, e.p.y, e.p.z, e.v.x, e.v.y, e.v.z, e.s, (float)e.car}) o.push_back(x);
	o[3] = (float)moving; o[4] = (float)W.events.size(); o[5] = (float)soft; o[6] = (float)W.softSteps; W.events.clear();
}

std::vector<float> run(Solver &S, int64_t op, const float *f, int64_t nf, const int32_t *i, int64_t ni) {
	std::vector<float> o; World &W = S.W; auto F = [&](int k, float d = 0) { return k < nf ? f[k] : d; }; auto I = [&](int k, int d = 0) { return k < ni ? (int)i[k] : d; };
	switch (op) {
		case VERSION: return {API, (float)std::thread::hardware_concurrency()};
		case MODEL: {
			std::lock_guard<std::mutex> l(gate); int at = -1; for (size_t k = 0; k < models.size(); k++) if (ni > 0 && models[k]->id == i[0]) at = (int)k;
			if (at < 0) { auto m = std::make_unique<Model>(); if (!m->load(f, (int)nf, i, (int)ni)) return {-1}; models.push_back(std::move(m)); binders.emplace_back(); at = (int)models.size() - 1; }
			Model &q = *models[at]; o = {(float)at, (float)q.nn, (float)q.ns, (float)q.nt, q.mass, q.length, q.roof, q.width}; for (int k = 0; k < 4; k++) for (float x : {q.whC[k].x, q.whC[k].y, q.whC[k].z, q.whR[k], q.whW[k]}) o.push_back(x); return o;
		}
		case CLEAR: W = World(); W.gravity = F(0, 9.80665f); W.seed = (int)F(1); return {1};      // gravity, and a number that makes no two runs quite alike
		case CAR: {
			int k = I(0, -1); if (k < 0 || k >= (int)models.size() || W.cars.size() >= 12) return {-1}; W.cars.emplace_back(); Car &c = W.cars.back(); c.index = (int)W.cars.size() - 1; c.seed = W.seed + 2 * c.index; c.payload = F(11); c.build(*models[k], {F(0), F(1), F(2)}, F(3), F(4));
			c.set.power = F(5, 1e5f); c.set.top = F(6, 60); c.set.mu = F(7, 1); c.set.cda = F(8, 0.7f); c.set.drive = (int)F(9); c.set.rocket = F(10);
			if (F(12) != 0) { Q q = rotv(v3(F(12), 0, 0)); M3 R = mat(q); c.H.x = mul(R, c.H.x); c.H.q = norm(mul(q, c.H.q)); c.eng.x = mul(R, c.eng.x); c.eng.q = norm(mul(q, c.eng.q)); for (Wheel &w : c.wh) { w.b.x = mul(R, w.b.x); w.b.q = norm(mul(q, w.b.q)); } c.fitQ = c.H.q; }
			return {(float)c.index};
		}
		case SHAPE: {
			Shape s; s.type = I(0); s.kind = I(1); if (s.type < 0 || s.type > Shape::STAIRS) return {-1}; s.c = {F(0), F(1), F(2)}; s.h = v3(F(3), F(4), F(5)); s.R = mat(norm(Q{F(6), F(7), F(8), F(9, 1)})); s.mu = F(10, 0.5f); s.v = v3(F(11), F(12), F(13)); s.w = v3(F(14), F(15), F(16)); s.belt = v3(F(17), F(18), F(19)); s.axis = norm(v3(F(20, 1), F(21), F(22))); s.m = std::max(1.0f, F(23, 1)); s.hold = F(24); s.holdRate = F(25); s.maxTravel = F(26, 1e9f); s.speed = F(27); s.gone = F(28, 1e9f); s.minTravel = F(29, -1e9f); s.radius = s.type == Shape::CYL ? std::sqrt(s.h.x * s.h.x + s.h.y * s.h.y) : len(s.h); W.shapes.push_back(s); return {(float)(W.shapes.size() - 1)};
		}
		case SHAPE_SET:   // pairs (shape, what), four numbers each
			for (int k = 0; 2 * k + 1 < ni; k++) {
				int id = i[2 * k]; if (id < 0 || id >= (int)W.shapes.size() || 4 * k + 3 >= nf) continue; Shape &s = W.shapes[id]; const float *q = f + 4 * k;
				switch (i[2 * k + 1]) { case 0: s.on = q[0] > 0; break; case 1: s.c = {q[0], q[1], q[2]}; break; case 2: s.v = v3(q[0], q[1], q[2]); break; case 3: s.w = v3(q[0], q[1], q[2]); break; case 4: s.R = mat(norm(Q{q[0], q[1], q[2], q[3]})); break; case 5: s.belt = v3(q[0], q[1], q[2]); break; case 6: s.speed = q[0]; break; case 7: s.hold = q[0]; s.holdRate = q[1]; break; case 8: s.mu = q[0]; break; case 9: s.maxTravel = q[0]; break; case 10: s.kind = (int)q[0]; break; }
			}
			return {1};
		case FIELD: if ((int)F(0) == 4) { for (Car &c : W.cars) c.ctl.carry = F(1); return {1}; } W.field = {(int)F(0), F(1), F(2), F(3), F(4), F(5)}; return {1};
		case CONTROL: { int k = I(0); if (k < 0 || k >= (int)W.cars.size()) return {-1}; Car &c = W.cars[k]; c.ctl = {clampf(F(0), 0, 1), clampf(F(1), 0, 1), clampf(F(2), -1, 1), clampf(F(3), 0, 1), clampf(F(4), 0, 1), c.ctl.carry}; if (nf > 5) c.set.rocket = f[5]; if (nf > 6) c.set.mu = f[6]; if (nf > 7) c.asleep = f[7] > 0; return {1}; }
		case STEP: { float done = 0; if (nf > 0 && f[0] > 0) W.advance(f[0], F(1), done); stateOf(W, done, o); return o; }
		case STATE: stateOf(W, 0, o); return o;
		case NODES: {   // two texels of four half floats per node: how far it moved in the car's own axes and its wear, the turn of the metal there
			int k = I(0), w = std::max(1, I(1, 1024)); if (k < 0 || k >= (int)W.cars.size()) return o; Car &c = W.cars[k]; if (c.soft) c.fit(); std::vector<float> p(4 * c.nn), q(4 * c.nn); c.nodes(p.data(), q.data()); size_t rows = (2 * (size_t)c.nn + 4 + w - 1) / w; o.assign(rows * w * 2, 0); V3 a = v3(1e9f, 1e9f, 1e9f), b = -a, a2 = a, b2 = b; uint16_t *out = (uint16_t *)o.data();
			for (int n = 0; n < c.nn; n++) {
				Q r = {q[4 * n], q[4 * n + 1], q[4 * n + 2], q[4 * n + 3]}; V3 at = v3(p[4 * n], p[4 * n + 1], p[4 * n + 2]), s = c.M->pos[n], u = at - s; if (!okv(u) || len2(u) > 9e6f) { u = v3(0, -50, 0); r = qid(); } else { a = v3(std::min(a.x, at.x), std::min(a.y, at.y), std::min(a.z, at.z)); b = v3(std::max(b.x, at.x), std::max(b.y, at.y), std::max(b.z, at.z)); if (c.nodeOn[n] && !c.island[n]) { a2 = v3(std::min(a2.x, at.x), std::min(a2.y, at.y), std::min(a2.z, at.z)); b2 = v3(std::max(b2.x, at.x), std::max(b2.y, at.y), std::max(b2.z, at.z)); } }
				uint16_t *t = out + 8 * n; t[0] = half(u.x); t[1] = half(u.y); t[2] = half(u.z); t[3] = half(p[4 * n + 3]); t[4] = half(r.x); t[5] = half(r.y); t[6] = half(r.z); t[7] = half(r.w);
			}
			{ uint16_t *t = out + 8 * c.nn; float d[4]; c.depths(p.data(), d); t[3] = half(d[0]); t[7] = half(d[1]); t[11] = half(d[2]); t[15] = half(d[3]); t[0] = half(a.x); t[1] = half(a.y); t[2] = half(a.z); t[4] = half(b.x); t[5] = half(b.y); t[6] = half(b.z); t += 8; t[0] = half(a2.x); t[1] = half(a2.y); t[2] = half(a2.z); t[4] = half(b2.x); t[5] = half(b2.y); t[6] = half(b2.z); }     // four more texels: how far the net reaches, and how far what still holds together does; in their fourth places how deep it was driven in: front, rear, side (left below zero), top
			return o;
		}
		case MESH: {   // ints: model, kind, longest edge in mm (0: as long as the net's own), then the triangles; floats: transform to the car (4 columns), then the places
			int k = I(0, -1); if (k < 0 || k >= (int)models.size() || nf < 12 || ni < 3) return {0, 0}; std::lock_guard<std::mutex> l(gate); if (!binders[k]) { binders[k] = std::make_unique<Binder>(); binders[k]->build(*models[k]); }
			int nv = (int)((nf - 12) / 3), kind = i[1]; std::vector<V3> p(nv); V3 a = v3(f[0], f[1], f[2]), b = v3(f[3], f[4], f[5]), c = v3(f[6], f[7], f[8]), t = v3(f[9], f[10], f[11]); for (int n = 0; n < nv; n++) { const float *q = f + 12 + 3 * n; p[n] = a * q[0] + b * q[1] + c * q[2] + t; }
			std::vector<int> idx; if (ni > 3) idx.assign(i + 3, i + ni); else for (int n = 0; n < nv; n++) idx.push_back(n); for (int &n : idx) if (n < 0 || n >= nv) n = 0; idx.resize(idx.size() / 3 * 3);
			S.ref.split(p, idx.data(), (int)idx.size(), i[2] > 0 ? i[2] * 1e-3f : clampf(0.95f * binders[k]->edge, 0.07f, 0.2f)); size_t n2 = S.ref.pos.size(); S.ref.tie.resize(4 * n2); binders[k]->all(S.ref.pos, kind, S.ref.tie.data()); return {(float)n2, (float)S.ref.index.size()};
		}
		case TIE: return S.ref.tie;
		case INDEX: o.resize(S.ref.index.size()); std::memcpy(o.data(), S.ref.index.data(), 4 * o.size()); return o;
		case ATTR: {   // carries another array of the same mesh over to the split one
			int st = I(0, 3); bool unit = I(1) > 0; size_t n0 = S.ref.base, n2 = S.ref.pos.size(); if ((size_t)nf < n0 * st) return o; o.resize(n2 * st); std::memcpy(o.data(), f, 4 * n0 * st);
			for (size_t n = n0; n < n2; n++) { const float *a = &o[(size_t)S.ref.from[2 * (n - n0)] * st], *b = &o[(size_t)S.ref.from[2 * (n - n0) + 1] * st]; float *c = &o[n * st]; for (int j = 0; j < st; j++) c[j] = 0.5f * (a[j] + b[j]); if (unit) { float l = std::sqrt(c[0] * c[0] + c[1] * c[1] + c[2] * c[2]); if (l > 1e-6f) for (int j = 0; j < 3; j++) c[j] /= l; if (st == 4) c[3] = a[3]; } }
			return o;
		}
		case REST: {   // the net itself: places of the skin, then its triangles
			int k = I(0, -1); if (k < 0 || k >= (int)models.size()) return o; Model &m = *models[k]; if (I(1)) { for (int n = 0; n < m.nn; n++) for (float x : {m.pos[n].x, m.pos[n].y, m.pos[n].z}) o.push_back(x); return o; } /* or of all its nodes */ o.reserve(2 + 3 * m.ns + 4 * m.nt); o.push_back((float)m.ns); o.push_back((float)m.nt); for (int n = 0; n < m.ns; n++) { o.push_back(m.pos[n].x); o.push_back(m.pos[n].y); o.push_back(m.pos[n].z); } for (int n = 0; n < m.nt; n++) { for (int j = 0; j < 3; j++) o.push_back(bits(m.tri[3 * n + j])); o.push_back(bits(m.grp[n])); } return o;
		}
		case LIMITS: if (nf > 0 && f[0] > 0) T.thaw = f[0]; W.threads = I(0, W.threads); return {1};
	}
	return o;
}

// ---------------------------------------------------------------- engine side
GDExtensionInterfaceGetProcAddress proc; GDExtensionClassLibraryPtr library;
GDExtensionInterfaceClassdbConstructObject2 construct; GDExtensionInterfaceObjectSetInstance attach; GDExtensionInterfaceStringNameNewWithLatin1Chars nameOf; GDExtensionInterfaceStringNewWithUtf8Chars textOf;
GDExtensionInterfacePackedFloat32ArrayOperatorIndex fAt; GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst fAtC; GDExtensionInterfacePackedInt32ArrayOperatorIndexConst iAtC;
GDExtensionPtrBuiltInMethod fSize, iSize, fResize; GDExtensionPtrConstructor fNew; GDExtensionPtrDestructor fFree, iFree; GDExtensionVariantFromTypeConstructorFunc fToVar; GDExtensionTypeFromVariantConstructorFunc varToF, varToI, varToInt;
alignas(8) uint8_t snClass[8], snParent[8], snRun[8], snOp[8], snF[8], snI[8], snNone[8]; alignas(8) uint8_t strNone[8];
struct Arr { alignas(8) uint8_t b[16]; };

void answer(const std::vector<float> &v, void *arr) { int64_t n = (int64_t)v.size(), r = 0; const void *a[1] = {&n}; fResize(arr, a, &r, 1); if (n) std::memcpy(fAt(arr, 0), v.data(), 4 * n); }
void work(Solver *s, int64_t op, const void *fa, const void *ia, void *out) {
	int64_t nf = 0, ni = 0; fSize((void *)fa, nullptr, &nf, 0); iSize((void *)ia, nullptr, &ni, 0); answer(run(*s, op, nf ? fAtC(fa, 0) : nullptr, nf, ni ? iAtC(ia, 0) : nullptr, ni), out);
}
void ptrcall(void *, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *a, GDExtensionTypePtr r) { work((Solver *)self, *(const int64_t *)a[0], a[1], a[2], r); }
void call(void *, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *e) {
	if (n < 3) { e->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; e->argument = 3; e->expected = 3; return; } int64_t op = 0; Arr f, i, o; varToInt(&op, (void *)a[0]); varToF(&f, (void *)a[1]); varToI(&i, (void *)a[2]); fNew(&o, nullptr);
	work((Solver *)self, op, &f, &i, &o); fToVar(r, &o); fFree(&o); fFree(&f); iFree(&i); e->error = GDEXTENSION_CALL_OK;
}
GDExtensionObjectPtr create(void *, GDExtensionBool) { GDExtensionObjectPtr o = construct(snParent); Solver *s = new Solver(); s->object = o; attach(o, snClass, s); return o; }
void destroy(void *, GDExtensionClassInstancePtr s) { delete (Solver *)s; }

void init(void *, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	nameOf(snClass, "CrashSolver", 0); nameOf(snParent, "RefCounted", 0); nameOf(snRun, "run", 0); nameOf(snOp, "op", 0); nameOf(snF, "floats", 0); nameOf(snI, "ints", 0); nameOf(snNone, "", 0); textOf(strNone, "");
	GDExtensionClassCreationInfo4 c; std::memset(&c, 0, sizeof c); c.is_exposed = 1; c.create_instance_func = create; c.free_instance_func = destroy;
	((GDExtensionInterfaceClassdbRegisterExtensionClass4)proc("classdb_register_extension_class4"))(library, snClass, snParent, &c);
	auto prop = [](GDExtensionVariantType t, void *name) { GDExtensionPropertyInfo p; p.type = t; p.name = name; p.class_name = snNone; p.hint = 0; p.hint_string = strNone; p.usage = 6; return p; };
	GDExtensionPropertyInfo args[3] = {prop(GDEXTENSION_VARIANT_TYPE_INT, snOp), prop(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, snF), prop(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, snI)}, ret = prop(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, snNone);
	GDExtensionClassMethodArgumentMetadata md[3] = {GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE, GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE, GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE};
	GDExtensionClassMethodInfo m; std::memset(&m, 0, sizeof m); m.name = snRun; m.call_func = call; m.ptrcall_func = ptrcall; m.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT; m.has_return_value = 1; m.return_value_info = &ret; m.argument_count = 3; m.arguments_info = args; m.arguments_metadata = md;
	((GDExtensionInterfaceClassdbRegisterExtensionClassMethod)proc("classdb_register_extension_class_method"))(library, snClass, &m);
}
void quit(void *, GDExtensionInitializationLevel level) { if (level == GDEXTENSION_INITIALIZATION_SCENE) ((GDExtensionInterfaceClassdbUnregisterExtensionClass)proc("classdb_unregister_extension_class"))(library, snClass); }
}   // namespace

extern "C" __attribute__((visibility("default")))
#ifdef _WIN32
__declspec(dllexport)
#endif
GDExtensionBool qirol_crash_init(GDExtensionInterfaceGetProcAddress p, GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) {
	proc = p; library = l; construct = (GDExtensionInterfaceClassdbConstructObject2)p("classdb_construct_object2"); attach = (GDExtensionInterfaceObjectSetInstance)p("object_set_instance"); nameOf = (GDExtensionInterfaceStringNameNewWithLatin1Chars)p("string_name_new_with_latin1_chars"); textOf = (GDExtensionInterfaceStringNewWithUtf8Chars)p("string_new_with_utf8_chars");
	fAt = (GDExtensionInterfacePackedFloat32ArrayOperatorIndex)p("packed_float32_array_operator_index"); fAtC = (GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst)p("packed_float32_array_operator_index_const"); iAtC = (GDExtensionInterfacePackedInt32ArrayOperatorIndexConst)p("packed_int32_array_operator_index_const");
	auto method = (GDExtensionInterfaceVariantGetPtrBuiltinMethod)p("variant_get_ptr_builtin_method"); auto ctor = (GDExtensionInterfaceVariantGetPtrConstructor)p("variant_get_ptr_constructor"); auto dtor = (GDExtensionInterfaceVariantGetPtrDestructor)p("variant_get_ptr_destructor"); auto from = (GDExtensionInterfaceGetVariantFromTypeConstructor)p("get_variant_from_type_constructor"); auto to = (GDExtensionInterfaceGetVariantToTypeConstructor)p("get_variant_to_type_constructor");
	if (!construct || !attach || !nameOf || !textOf || !fAt || !fAtC || !iAtC || !method || !ctor || !dtor || !from || !to) return 0;
	alignas(8) static uint8_t size[8], resize[8]; nameOf(size, "size", 0); nameOf(resize, "resize", 0); const auto FA = GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY; const auto IA = GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY;
	fSize = method(FA, size, 3173160232LL); iSize = method(IA, size, 3173160232LL); fResize = method(FA, resize, 848867239LL); fNew = ctor(FA, 0); fFree = dtor(FA); iFree = dtor(IA); fToVar = from(FA); varToF = to(FA); varToI = to(IA); varToInt = to(GDEXTENSION_VARIANT_TYPE_INT);
	if (!fSize || !iSize || !fResize || !fNew || !fFree || !iFree || !fToVar || !varToF || !varToI || !varToInt) return 0;
	r->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE; r->userdata = nullptr; r->initialize = init; r->deinitialize = quit; return 1;
}
