# pack.py OUT.dat case=file ...: all load cases into one gzip file for the game (half floats, one row block per depth).
import numpy as np, json, gzip, sys, struct
from concurrent.futures import ThreadPoolExecutor
from scipy.spatial import cKDTree, ConvexHull
C = np.load('ctrl.npz'); v, ng, F = C['v'].astype(float), C['ng'], C['f']; N = len(v); W = 1024; rows = (N + W - 1) // W
fn = np.cross(v[F[:, 1]] - v[F[:, 0]], v[F[:, 2]] - v[F[:, 0]]); n0 = np.zeros_like(v)
for k in range(3): np.add.at(n0, F[:, k], fn)
n0 /= np.maximum(np.linalg.norm(n0, axis=1), 1e-12)[:, None]
MIR = {2: 3, 3: 2, 5: 6, 6: 5, 9: 10, 10: 9}
for i in range(3): MIR[20 + i] = 23 + i; MIR[23 + i] = 20 + i; MIR[26 + i] = 29 + i; MIR[29 + i] = 26 + i
def mirror(u, n, w):
    U, Nn, Wn = np.zeros_like(u), np.zeros_like(n), np.zeros_like(w); s = np.array([1, 1, -1.0])
    for g in np.unique(ng):
        a = np.flatnonzero(ng == g); b = np.flatnonzero(ng == MIR.get(g, g)); d, k = cKDTree(v[b]).query(v[a] * s, k=3); q = 1 / (d + 1e-4); q /= q.sum(1)[:, None]; h = b[k]
        U[:, a] = np.einsum('knjc,nj->knc', u[:, h], q) * s; Wn[:, a] = np.einsum('knj,nj->kn', w[:, h], q)
    for i in range(len(U)):
        V = v + U[i]; f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); m = np.zeros_like(v)
        for k in range(3): np.add.at(m, F[:, k], f)
        Nn[i] = m / np.maximum(np.linalg.norm(m, axis=1), 1e-12)[:, None]
    return U, Nn, Wn
def block(u, w, n):
    K = len(u); A = np.zeros((K + 1, rows * W, 4), np.float16); B = np.zeros((K + 1, rows * W, 4), np.float16)
    q = lambda a, s: np.round(a * s) / s   # half a millimetre, 1/256 of a normal: what the eye cannot tell, and half the file
    A[1:, :N, :3] = q(u, 2048); A[1:, :N, 3] = q(w, 64); B[0, :N, :3] = q(n0, 256); B[1:, :N, :3] = q(n, 256); return gzip.compress(A.tobytes() + B.tobytes(), 9, mtime=0)
import trimesh
sc = trimesh.load('../../models/vehicles/nissan_350z_2003.glb'); lo, hi = sc.bounds
# points of the bumper covers for their rigid-body motion: spread over the cover, corners first
def spread(g):
    bn = np.flatnonzero(ng == g); pick = [int(bn[np.argmax(v[bn, 2])])]
    while len(pick) < 40: d, _ = cKDTree(v[pick]).query(v[bn]); pick.append(int(bn[np.argmax(d)]))
    return [dict(n=i, x=[round(float(c), 4) for c in v[i]]) for i in pick]
# the number plates ride on five points of the bumper cover behind them
def carry(g, sign, y0):
    bn = np.flatnonzero(ng == g); xm = (v[bn, 0] * sign).max(); out = []
    for z in np.linspace(-0.26, 0.26, 5):
        d = np.linalg.norm((v[bn] - [sign * xm, y0, z]) * [0.6, 1.0, 1.6], axis=1); out.append(int(bn[np.argmin(d)]))
    x = float(sign * ((v[out, 0] * sign).max() + 0.008)); print('plate', g, round(x, 3), np.round(v[out], 3).tolist()); return dict(n=out, x=x)
# where a flat road can meet the car in a fall, whatever its attitude: hull points spread over the body, the edges
# that come next once those have given way, and three points of every tyre (w: which wheel, tread: it rolls on this one)
def touch():
    body = np.flatnonzero((ng < 20) & (ng != 12)); hv = body[ConvexHull(v[body]).vertices]; right = hv[v[hv, 2] > 0.25]; out = []
    pick = [int(right[np.argmax(v[right] @ np.array(d))]) for d in ((1, -.3, .3), (-1, -.2, .3), (0, 1, .3), (0, 0, 1.0))]
    while len(pick) < 16: d, _ = cKDTree(v[pick]).query(v[right]); pick.append(int(right[np.argmax(d)]))
    near = lambda p: int(body[np.argmin(np.linalg.norm(v[body] - np.array(p), axis=1))])
    pick += [near(p) for p in ((-.1, .69, .86), (.95, .92, .62), (.2, 1.25, .46), (-.7, 1.3, .46), (-1.6, 1.0, .6), (.55, .25, .8), (-.75, .25, .8))]
    for i in pick: out += [(i, -1, 0), (near(v[i] * [1, 1, -1]), -1, 0)]
    for w in range(4):
        t = np.flatnonzero(ng == 20 + 3 * w); c = (v[t].min(0) + v[t].max(0)) / 2; so = np.sign(c[2]); wall = t[v[t, 2] * so > (v[t, 2] * so).max() - 0.012]
        out.append((int(t[np.argmin(v[t, 1] + 0.2 * np.abs(v[t, 2] - c[2]) + 0.2 * np.abs(v[t, 0] - c[0]))]), w, 1))
        out += [(int(wall[np.argmin(np.linalg.norm(v[wall, :2] - c[:2] - [dx, 0.1], axis=1))]), w, 0) for dx in (-0.27, 0.27)]
    return [dict(n=i, x=[round(float(q), 4) for q in v[i]], w=w, tread=k, cover=int(ng[i] in (1, 7))) for i, w, k in out]
ylo, yh = float(lo[1]), float(hi[1] - lo[1])
head = dict(nodes=N, width=W, rows=rows, size=[float(x) for x in hi - lo], origin=[float((lo[0] + hi[0]) / 2), float(lo[1]), float((lo[2] + hi[2]) / 2)], panels={'1': spread(1), '7': spread(7)}, plates={'1': carry(1, 1, ylo + 0.295 * yh), '7': carry(7, -1, ylo + 0.46 * yh)}, cases={}); body = b''; print('box', head['size'], head['origin'])
jobs = []
def swap(name):
    for a, b in (('FL', 'FR'), ('FR', 'FL'), ('RL', 'RR'), ('RR', 'RL')):
        if name.startswith(a + ' '): return b + name[2:]
    return name
for arg in sys.argv[2:]:
    name, f = arg.split('='); z = np.load(f + '.npz'); j = json.load(open(f + '.json')); jobs.append((name, z['u'], z['n'], z['w'], j))
    if name in ('side_l', 'post_l', 'flank_l'):
        u, n, w = mirror(z['u'].astype(float), z['n'], z['w'].astype(float)); r = json.loads(json.dumps(j)); sw = {'FL': 'FR', 'FR': 'FL', 'RL': 'RR', 'RR': 'RL'}
        r['hub'] = {sw[k]: [[h[0], h[1], -h[2], h[3], h[4], -h[5], -h[6], -h[7], h[8], h[9], h[10], -h[11]] for h in q] for k, q in j['hub'].items()}
        r['fail'] = {swap(k): dict(q, a=[q['a'][0], q['a'][1], -q['a'][2]]) for k, q in j['fail'].items()}
        r['wheel'] = {sw[k]: q for k, q in j['wheel'].items()}; r['hub0'] = {sw[k]: [q[0], q[1], -q[2]] for k, q in j['hub0'].items()}
        for key in ('crack', 'shattered'): r[key] = dict(screen=j[key]['screen'], glass_l=j[key]['glass_r'], glass_r=j[key]['glass_l'])
        for key in ('yaw', 'drift', 'swing'):
            if key in r: r[key] = [-q for q in r[key]]
        jobs.append((name[:-1] + 'r', u, n, w, r))
with ThreadPoolExecutor(4) as pool:
    for (name, u, n, w, j), g in zip(jobs, pool.map(lambda q: block(q[1], q[3], q[2]), jobs)): head['cases'][name] = dict(j, offset=len(body), bytes=len(g), k=len(u)); body += g
head['touch'] = touch()
print('touch', len(head['touch']), [(q['x'], q['w']) for q in head['touch']][::2])
# what the sun sees instead of the detailed model: the opaque control surface without the wheels, one set per loose cover
head['shade'] = []
for groups in ([1], [7], [q for q in np.unique(C['g']) if q not in (1, 7, 8, 9, 10) and q < 20]):
    T = F[np.isin(C['g'], groups)]; a, inv = np.unique(T, return_inverse=True); bind = np.stack([a, a, a, 0 * a], 1).astype(np.float32)
    g = gzip.compress((np.round(v[a] * 2048) / 2048).astype(np.float32).tobytes() + bind.tobytes() + inv.astype(np.int32).tobytes(), 9, mtime=0)
    head['shade'].append(dict(group=int(groups[0]) if len(groups) == 1 else 0, nodes=len(a), corners=int(T.size), offset=len(body), bytes=len(g))); body += g
print('shade', [(q['group'], q['corners'] // 3, q['bytes']) for q in head['shade']])
h = json.dumps(head).encode(); open(sys.argv[1], 'wb').write(struct.pack('<I', len(h)) + h + body); print('packed', list(head['cases']), len(body) // 1024, 'KB')
