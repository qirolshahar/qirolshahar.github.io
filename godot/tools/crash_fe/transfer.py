# transfer.py CASE RUNDIR FRAMES K OUT: one finite-element run -> displacement of the control surface at K crush depths.
import numpy as np, json, sys, trimesh
from energy import take, by_work
GLB = '../../models/vehicles/nissan_350z_2003.glb'
case, run, fr, K, out = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5]
M = json.load(open(run + '/Z350_meta.json')); z = np.load(fr, allow_pickle=True); C = np.load('ctrl.npz')
pos = z['pos'].astype(np.float64); ids = z['id']; t = z['t']; ix = np.zeros(max(ids.max(), M['nodes']) + 2, int); ix[ids] = np.arange(len(ids))
X = pos[0]; U = pos - X; S = len(t)
at = lambda name: ix[np.array(M['parts'][name]['nodes'])]
def fit(A, B):   # rigid motion of B relative to A
    a, b = A.mean(0), B.mean(0); u, _, v = np.linalg.svd((A - a).T @ (B - b)); d = np.sign(np.linalg.det(v.T @ u.T)); R = v.T @ np.diag([1, 1, d]) @ u.T; return R, b - R @ a
if case == 'front':
    ref = np.concatenate([at('floor'), at('sill')]); ref = ref[(X[ref, 0] < 0.2) & (X[ref, 0] > -0.9)]
    trav = np.median(U[:, ref, 0], axis=1); gap = M['xw'] - X[np.concatenate([at('bumper'), at('shell')]), 0].max(); depth = np.maximum(trav - gap, 0)
    U = U - np.stack([trav, 0 * trav, 0 * trav], 1)[:, None, :]
elif case in ('offset', 'post', 'post_l'):
    # the car swings round the obstacle: its shape is taken in a frame that travels and turns with the cabin
    ref = np.concatenate([at('floor'), at('sill')]); ref = ref[(X[ref, 0] < 0.2) & (X[ref, 0] > -0.9)]; lo, hi = trimesh.load(GLB).bounds; c0 = np.array([(lo[0] + hi[0]) / 2, 0.4, (lo[2] + hi[2]) / 2]); way = []
    for s in range(S):
        R, T = fit(X[ref], pos[s, ref]); a = np.arctan2(-R[2, 0], R[0, 0]); c = R @ c0 + T; Y = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
        U[s] = (pos[s] - [c[0], 0, c[2]]) @ Y + [c0[0], 0, c0[2]] - X; way.append([c[0] - c0[0], c[2] - c0[2], a])
    way = np.array(way); trav = way[:, 0]; depth = np.maximum(trav - 0.003, 0); print('yaw deg', np.round(np.degrees(way[:, 2]), 1), 'drift', np.round(way[:, 1], 3))
elif case == 'tail':
    ref = np.concatenate([at('floor'), at('sill')]); ref = ref[(X[ref, 0] < 0.6) & (X[ref, 0] > -0.5)]
    trav = -np.median(U[:, ref, 0], axis=1); gap = X[np.concatenate([at('rear'), at('shell'), at('spoiler')]), 0].min() - M['xt']; depth = np.maximum(trav - gap, 0)
    U = U + np.stack([trav, 0 * trav, 0 * trav], 1)[:, None, :]
elif case == 'side':
    ref = np.concatenate([at('floor'), at('sill'), at('roofrail')]); ref = ref[X[ref, 2] > 0.15]
    for s in range(S): R, T = fit(X[ref], pos[s, ref]); U[s] = (pos[s] - T) @ R - X
    h = at('hammer'); hz = np.median(U[:, h, 2], axis=1); depth = np.maximum(hz - 0.02, 0)
elif case == 'flank':
    # flat on its side: the far half of the floor and roof keeps its shape; the depth is what it has come closer to the road
    ref = np.concatenate([at('floor'), at('sill'), at('roofrail')]); ref = ref[X[ref, 2] > 0.15]; c0 = np.array([-0.05, 0.6, 0.0]); trav = np.zeros(S)
    for s in range(S): R, T = fit(X[ref], pos[s, ref]); U[s] = (pos[s] - T) @ R - X; trav[s] = -(R @ c0 + T - c0)[2]
    depth = np.maximum(trav - 0.003, 0)
elif case == 'press':
    depth = np.maximum(M['V0'] * t - 0.004, 0)
else:
    ref = np.concatenate([at('floor'), at('sill')]); ref = ref[np.abs(X[ref, 0] + 0.2) < 0.6]
    # The floor stops within its ground clearance; the rest of the body keeps sagging. The depth here is the mean
    # fall of the outer panels, up to the moment they start to come back up with the rebound.
    pan = np.unique(np.concatenate([at(k) for k in ('hood', 'shell', 'door_l', 'door_r', 'wing_l', 'wing_r', 'bumper', 'rear')])); fall = -U[:, pan, 1].mean(1)
    depth = np.maximum.accumulate(fall) + 1.0 * t; e_ = int(np.argmax(fall)) + 1; depth[e_ + 1:] = depth[min(e_, S - 1)] - 1e-6
im = int(np.argmax(depth)); dep = np.maximum.accumulate(depth[:im + 1])
print(case, 't', np.round(t * 1000, 1)); print('depth', np.round(depth, 3))
# deleted elements: a node left without elements would fly on; it follows its living neighbours instead
num = {}; e = 1; owner = {}
for k, Fc in M['faces'].items():
    q = [f for f in Fc if len(f) == 4]; tr = [f for f in Fc if len(f) == 3]; num[k] = (e, q, e + len(q), tr); e += len(Fc)
skinp = ['shell', 'bumper', 'wing_l', 'wing_r', 'hood', 'door_l', 'door_r', 'rear', 'screen', 'glass_l', 'glass_r', 'back', 'spoiler']
from scipy.spatial import cKDTree
gone = {}
for name in list(M['faces']):
    if name not in skinp and not name.startswith(('tyre', 'rim', 'spokes')): continue
    e0, q, e1, tr = num[name]; els = [(e0 + i, f) for i, f in enumerate(q)] + [(e1 + i, f) for i, f in enumerate(tr)]; nn = np.unique(np.concatenate([f for _, f in els])); en = np.array([i for i, _ in els])
    for s in range(S):
        dead = set(int(i) for i in z['ero'][s]) if len(z['ero']) else set(); gone.setdefault(name, []).append(sum(int(i) in dead for i in en) / len(en))
        if gone[name][-1] == 0: continue
        live = np.unique(np.concatenate([f for i, f in els if i not in dead] or [nn[:1]])); lost = np.setdiff1d(nn, live)
        if len(lost) and len(live) > 4:
            d, k = cKDTree(X[ix[live]]).query(X[ix[lost]], k=3); w = 1 / (d + 1e-3); w /= w.sum(1)[:, None]; U[s, ix[lost]] = (U[s, ix[live]][k] * w[..., None]).sum(1)
# interpolation on the element the control node sits on, within its own panel
G2P = {0: ['shell'], 1: ['bumper'], 2: ['wing_l'], 3: ['wing_r'], 4: ['hood'], 5: ['door_l', 'glass_l'], 6: ['door_r', 'glass_r'], 7: ['rear'], 8: ['screen', 'shell'], 9: ['glass_l', 'door_l'], 10: ['glass_r', 'door_r'], 11: ['shell'], 12: ['spoiler']}
for wi, w in enumerate(('FL', 'FR', 'RL', 'RR')):
    for ti, tn in enumerate(('tyre', 'rim', 'spokes')): G2P[20 + wi * 3 + ti] = [f'{tn}_{w}']
cv, cg = C['v'].astype(float), C['ng']; HI = np.zeros((len(cv), 3), int); HW = np.zeros((len(cv), 3)); dist = np.zeros(len(cv))
for gk in np.unique(cg):
    F = []
    for p in G2P[gk]:
        for f in M['faces'].get(p, []): F += [f] if len(f) == 3 else [[f[0], f[1], f[2]], [f[0], f[2], f[3]]]
    F = ix[np.array(F)]; m = trimesh.Trimesh(X, F, process=False); sel = np.flatnonzero(cg == gk)
    q, d, ti = trimesh.proximity.closest_point(m, cv[sel]); b = trimesh.triangles.points_to_barycentric(X[F[ti]], q); HI[sel] = F[ti]; HW[sel] = np.clip(b, 0, 1); dist[sel] = d
HW /= HW.sum(1)[:, None]; print('host distance max/mean', dist.max().round(4), dist.mean().round(4))
# plastic strain: element values to nodes (largest neighbour), then to the control surface
emap = np.full(int(z['eid'].max()) + 2, -1); good = z['eid'] > 0; emap[z['eid'][good]] = np.flatnonzero(good); EN = np.zeros((S, len(ids)), np.float32); e = 1
for k, Fc in M['faces'].items():
    q = [f for f in Fc if len(f) == 4] + [f for f in Fc if len(f) == 3]
    if k in skinp or k.startswith(('tyre', 'rim', 'spokes')):
        en = emap[np.arange(e, e + len(q))]; nn = np.concatenate([ix[f] for f in q]); ee = np.repeat(en, [len(f) for f in q])
        for s in range(S): np.maximum.at(EN[s], nn, z['eps'][s][ee])
    e += len(Fc)
EC = np.einsum('snk,nk->sn', EN[:, HI], HW)
UC = np.einsum('snkc,nk->snc', U[:, HI], HW)
keys = np.linspace(0, dep[-1], K + 1)[1:]
def interp(arr, k):
    j = min(max(int(np.searchsorted(dep, k)), 1), len(dep) - 1); f = 0 if dep[j] == dep[j - 1] else (k - dep[j - 1]) / (dep[j] - dep[j - 1]); return (1 - f) * arr[j - 1] + f * arr[j]
UK = np.array([interp(UC, k) for k in keys])
# local plastic working from the change of edge lengths and fold angles of the control surface
F = C['f']; Tm = trimesh.Trimesh(cv, F, process=False); A, E = Tm.face_adjacency, Tm.face_adjacency_edges; n0 = Tm.face_normals; eu = Tm.edges_unique; l0 = np.linalg.norm(cv[eu[:, 0]] - cv[eu[:, 1]], axis=1)
def normals(V):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); vn = np.zeros_like(V)
    for k in range(3): np.add.at(vn, F[:, k], fn)
    return vn / np.maximum(np.linalg.norm(vn, axis=1), 1e-12)[:, None], fn / np.maximum(np.linalg.norm(fn, axis=1), 1e-12)[:, None]
vn0, _ = normals(cv); W = np.zeros((K, len(cv)), np.float32); NK = np.zeros((K, len(cv), 3), np.float32); crack = {'screen': [], 'glass_l': [], 'glass_r': []}
a0 = np.arccos(np.clip((n0[A[:, 0]] * n0[A[:, 1]]).sum(1), -1, 1))
for k in range(K):
    V = cv + UK[k]; vn, fn = normals(V); NK[k] = vn; bend = np.abs(np.arccos(np.clip((fn[A[:, 0]] * fn[A[:, 1]]).sum(1), -1, 1)) - a0); st = np.abs(np.linalg.norm(V[eu[:, 0]] - V[eu[:, 1]], axis=1) / l0 - 1)
    W[k] = np.clip(interp(EC, keys[k]) / 0.30, 0, 1)
    for nm, gi in (('screen', 8), ('glass_l', 9), ('glass_r', 10)):   # glass: cracks run about 12 cm ahead of where the pane has yielded
        m = np.flatnonzero(cg == gi); e = np.clip(interp(EC, keys[k])[m] / 0.004, 0, 1); d, j = cKDTree(cv[m]).query(cv[m], k=60, distance_upper_bound=0.12); e2 = np.append(e, 0)[j] * np.clip(1 - np.where(np.isfinite(d), d, 9) / 0.12, 0, 1)
        W[k, m] = np.maximum(e, e2.max(1)); crack[nm].append(round(float((W[k, m] > 0.15).mean()), 3))
    del bend, st
fail = {}
for sp in M['springs']:
    a, b = ix[sp['a']], ix[sp['b']]; L = np.linalg.norm(pos[:, a] - pos[:, b], axis=1) - np.linalg.norm(X[a] - X[b]); bad = np.flatnonzero(L > sp['dmax'])
    fail[sp['name']] = dict(depth=round(float(depth[bad[0]]), 3) if len(bad) and bad[0] <= im else (round(float(depth[im]), 3) if len(bad) else -1.0), a=[round(float(v), 3) for v in X[a]], max=round(float(L.max()), 4))
hub = {}
for w, n in M['hubs'].items():
    n = ix[np.array(n)]; hub[w] = []
    for k in keys: P = X[n] + interp(U[:, n], k); R, T = fit(X[n], P); hub[w].append([round(float(v), 4) for v in np.r_[R.ravel(), R @ X[n].mean(0) + T]])
hub0 = {w: [round(float(v), 4) for v in X[ix[np.array(n)]].mean(0)] for w, n in M['hubs'].items()}; wheel = {}
for wi, w in enumerate(('FL', 'FR', 'RL', 'RR')):   # how badly each wheel is bent or displaced
    m = (cg >= 20 + wi * 3) & (cg < 23 + wi * 3); wheel[w] = []
    for k in range(K):
        R, T = np.array(hub[w][k][:9]).reshape(3, 3), None; c0 = np.array(hub0[w]); P = cv[m] + UK[k, m]; Q = (cv[m] - c0) @ R.T + np.array(hub[w][k][9:]); ang = np.arccos(np.clip((np.trace(R) - 1) / 2, -1, 1))
        wheel[w].append(round(float(np.percentile(np.linalg.norm(P - Q, axis=1), 98) + max(0, np.linalg.norm(np.array(hub[w][k][9:]) - c0) - 0.03) + max(0, ang * 0.33 - 0.03)), 4))
# resistance per kilogram of car, from the speed the cabin loses: F/m = f + k x
load = [0, 0]
work = []
if case == 'drop':
    vel = np.gradient(np.median(pos[:, ref, 1], axis=1), t); vel[0] = -M['V0']; Wk = np.maximum.accumulate(0.5 * M['V0'] ** 2 - 0.5 * np.minimum(vel, 0) ** 2 + 9.81 * depth); work = [round(float(v), 2) for v in Wk]; print('work', work)
if case in ('front', 'tail'):
    ax = 0; vel = np.gradient(np.median(pos[:, ref, ax], axis=1), t) * (1 if case == 'front' else -1); vel[0] = M['V0']; m = (depth > 0.01) & (np.arange(S) <= im)
    x = depth[m]; Wk = 0.5 * M['V0'] ** 2 - 0.5 * vel[m] ** 2; sol = np.linalg.lstsq(np.stack([x, 0.5 * x * x], 1), Wk, rcond=None)[0]; load = [round(float(v), 2) for v in sol]; print('load f, k per kg', load, 'work', np.round(Wk, 1))
gl = {nm: [round(float(interp(np.array(gone.get(nm, [0] * S)), k)), 3) for k in keys] for nm in crack}
path = {}
if case in ('offset', 'post', 'post_l'):
    r = np.gradient(way, t, axis=0)[min(im + 1, S - 1)]     # still turning when the nose has stopped
    path = dict(yaw=[round(float(interp(way[:, 2], k)), 4) for k in keys], drift=[round(float(interp(way[:, 1], k)), 4) for k in keys], swing=[round(float(r[2]), 3), round(float(r[1]), 3)])
json.dump(dict(path, case=case, speed=M['V0'], keys=[round(float(k), 4) for k in keys], t=[round(float(v), 5) for v in t], depth=[round(float(v), 4) for v in depth], fail=fail, hub=hub, hub0=hub0, wheel=wheel, load=load, work=work, take=by_work(depth, work, keys) if case == 'drop' else take(run, t, depth, keys, case, M["V0"]), crack=crack, shattered=gl), open(out + '.json', 'w'))
np.savez_compressed(out + '.npz', u=UK.astype(np.float32), n=NK, w=W)
print('wheel', wheel); print('keys', np.round(keys, 3)); print('failed joints', {k: v['depth'] for k, v in fail.items() if v['depth'] >= 0}); print('cracks', crack); print('shattered', gl); print('max |u|', np.abs(UK).max().round(3))
