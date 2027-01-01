# light worked out beforehand: a picture of depth seen from the sun (sharp shade for ground and fronts alike), how much sky every
# corner sees, and the ground's own sky and lamps; then everything in pieces for the game
import sys, json, math, numpy as np, numba as nb, zipfile
D = sys.argv[1]; g = np.load(D + '/geo.npz'); plan = json.load(open(D + '/plan.json'))
sys.argv = ['gen.py', D]; H0 = 2.46
DB = np.array([180., 700.]) / math.hypot(180, 700); NB = np.array([DB[1], -DB[0]]); O = np.array([(67.01045 - 66.966) * 85707.86 - 342.8, -6769.3 - ((39.653 - 39.70178) * 110990 + 52.0)])
def G(P): s = P[:, 0] - 900.; t = P[:, 1] + 250.; e = O + s[:, None] * NB + t[:, None] * DB; return np.c_[e[:, 0], P[:, 2], -e[:, 1]]
def GN(N): e = N[:, :1] * NB + N[:, 1:2] * DB; return np.c_[e[:, 0], N[:, 2], -e[:, 1]]
SUN = np.array([.6862, .6293, .3649]); SUN /= np.linalg.norm(SUN)
rng = np.random.default_rng(3); T_ = np.array(plan['trees'], float)
def crowns(n=150, big=1.):
    """leaves of the crowns as loose cards, enough for a dappled shade"""
    tall = {15: 1.2, 14: 7, 0: 13, 1: 13, 2: 13, 6: 11, 7: 11, 8: 7, 9: 7, 10: 15, 11: 6, 12: 10, 13: 10}; out = []
    for u, v, h, k, s, a in T_:
        H = tall.get(int(k), 10) * s; r = H * (.36 if k != 10 else .14); q = rng.normal(size=(n, 3)); q /= np.linalg.norm(q, axis=1)[:, None]; q *= rng.uniform(.55, 1, (n, 1)) * [r, r, H * .36]; c = q + [u, v, h + H * .62]
        a_, b_ = rng.normal(size=(2, n, 3)); a_ *= .42 * big / np.linalg.norm(a_, axis=1)[:, None] * (H / 9); b_ *= .42 * big / np.linalg.norm(b_, axis=1)[:, None] * (H / 9); out.append(np.stack([c - a_ - b_, c + a_ - b_, c + b_ * 1.2], 1))
    return np.concatenate(out).reshape(-1, 3) if out else np.zeros((0, 3))
@nb.njit(cache=True)
def raster(P, T, W, H, Z):
    """the nearest depth (greatest z) of the triangles over a picture; P in pixels"""
    for i in range(len(T)):
        a, b, c = P[T[i, 0]], P[T[i, 1]], P[T[i, 2]]
        x0 = max(int(math.floor(min(a[0], b[0], c[0]))), 0); x1 = min(int(math.ceil(max(a[0], b[0], c[0]))), W - 1); y0 = max(int(math.floor(min(a[1], b[1], c[1]))), 0); y1 = min(int(math.ceil(max(a[1], b[1], c[1]))), H - 1)
        d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(d) < 1e-9: continue
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + .5, y + .5; w1 = ((px - a[0]) * (c[1] - a[1]) - (py - a[1]) * (c[0] - a[0])) / d; w2 = ((b[0] - a[0]) * (py - a[1]) - (b[1] - a[1]) * (px - a[0])) / d
                if w1 >= -1e-6 and w2 >= -1e-6 and w1 + w2 <= 1 + 1e-6:
                    z = a[2] + (b[2] - a[2]) * w1 + (c[2] - a[2]) * w2
                    if z > Z[y, x]: Z[y, x] = z
NAMES = ['mass', 'mid', 'near', 'deck', 'ground', 'water', 'train0', 'train1', 'wheel']
# ---- from the sun
W = 4096; rt = np.cross([0, 1., 0], SUN); rt /= np.linalg.norm(rt); up = np.cross(SUN, rt)
allp = np.concatenate([G(g[n + '_p']) for n in ('mass', 'deck', 'ground')]); sx = allp @ rt; sy = allp @ up; sz = allp @ SUN; lo = np.array([sx.min(), sy.min(), sz.min()]) - 4; hi = np.array([sx.max(), sy.max(), sz.max()]) + 4; Z = np.zeros((W, W), 'f4')
def sunward(P): q = G(P); return np.c_[(q @ rt - lo[0]) / (hi[0] - lo[0]) * W, (q @ up - lo[1]) / (hi[1] - lo[1]) * W, (q @ SUN - lo[2]) / (hi[2] - lo[2])]
for n in ('mass', 'mid', 'near', 'deck', 'ground'): raster(sunward(g[n + '_p']), g[n + '_t'], W, W, Z)
c = crowns(); raster(sunward(c), np.arange(len(c)).reshape(-1, 3), W, W, Z)
print('sun picture m/px', ((hi - lo)[:2] / W).round(3), 'depth', (hi - lo)[2].round(0)); q = np.clip(Z * 65535, 0, 65535).astype(np.uint16); np.stack([q >> 8, q & 255], -1).astype(np.uint8).tofile(D + '/sun.bin')
meta = dict(w=W, rt=(rt / (hi[0] - lo[0])).tolist(), up=(up / (hi[1] - lo[1])).tolist(), to=(SUN / (hi[2] - lo[2])).tolist(), lo=[-lo[0] / (hi[0] - lo[0]), -lo[1] / (hi[1] - lo[1]), -lo[2] / (hi[2] - lo[2])], depth=float(hi[2] - lo[2]))
# ---- the sky: over a picture of heights
U0, V0, S_, NU, NV = -640., -60., 1.5, 1600, 900; top = np.full((NV, NU), H0, 'f4'); tr = np.zeros((630, 1160), 'f4')
def plan_px(P): return np.c_[(P[:, 0] - U0) / S_, (P[:, 1] - V0) / S_, P[:, 2]]
for n in ('mass', 'mid'): raster(plan_px(g[n + '_p']).astype('f8'), g[n + '_t'], NU, NV, top)
@nb.njit(parallel=True, cache=True)
def sky(P, N, top, dirs):
    out = np.empty(len(P), np.float32)
    for i in nb.prange(len(P)):
        s = 0.; w = 0.
        for k in range(len(dirs)):
            d = dirs[k]; c = d[0] * N[i, 0] + d[1] * N[i, 1] + d[2] * N[i, 2]
            if c <= 0: continue
            w += c; x = P[i, 0] + N[i, 0] * 1.2; y = P[i, 1] + N[i, 1] * 1.2; z = P[i, 2] + .25; t = 1.5; ok = True; h = math.hypot(d[0], d[1])
            while t * h < 420. and z + d[2] * t < 260.:
                a = int((x + d[0] * t - U0) / S_); b = int((y + d[1] * t - V0) / S_)
                if a < 0 or b < 0 or a >= NU or b >= NV: break
                if top[b, a] > z + d[2] * t: ok = False; break
                t += max(1.5, t * .12)
            if ok: s += c
        out[i] = s / max(w, 1e-6)
    return out
k = np.arange(40) + .5; z = k / 40; ph = k * 2.399963; dirs = np.c_[np.sqrt(1 - z * z) * np.cos(ph), np.sqrt(1 - z * z) * np.sin(ph), z]
from scipy.ndimage import gaussian_filter
gw = 2.; uu, vv = np.meshgrid(np.arange(-600, 1720, gw) + 1, np.arange(-20, 1240, gw) + 1); q = np.c_[uu.ravel(), vv.ravel(), np.full(uu.size, H0 + .2)]; base = sky(q, np.tile([0, 0, 1.], (len(q), 1)), top, dirs).reshape(uu.shape)
for u, v, h, k, s, a in T_:                                     # under a crown there is less of it
    i, j = (u + 600) / gw, (v + 20) / gw; r = 4.2 * s; a0, b0 = int(i - 5), int(j - 5)
    for y in range(max(b0, 0), min(b0 + 11, tr.shape[0])):
        for x in range(max(a0, 0), min(a0 + 11, tr.shape[1])): tr[y, x] = max(tr[y, x], .62 * math.exp(-((x - i) ** 2 + (y - j) ** 2) * gw * gw / (2 * r * r)))
base = gaussian_filter(base, .6) * (1 - tr); lamp = np.zeros(uu.shape, 'f4')
for u, v, h in plan['lamps']:
    r = int(h * 4 / gw); i, j = int((u + 600) / gw), int((v + 20) / gw); y0, y1, x0, x1 = max(j - r, 0), min(j + r, uu.shape[0]), max(i - r, 0), min(i + r, uu.shape[1]); d2 = ((uu[y0:y1, x0:x1] - u) ** 2 + (vv[y0:y1, x0:x1] - v) ** 2) / h ** 2; lamp[y0:y1, x0:x1] += 1 / (1 + d2) ** 1.5 * np.clip(1 - np.sqrt(d2) / 4, 0, 1) * (1. if h > 6 else .6)
np.stack([np.clip(base * 255, 0, 255), np.clip(lamp * 160, 0, 255)], -1).astype(np.uint8).tofile(D + '/amb.bin'); meta.update(aw=uu.shape[1], ah=uu.shape[0], amb=[-600., -20., uu.shape[1] * gw, uu.shape[0] * gw])
R3 = np.array([[NB[0], 0, -NB[1]], [DB[0], 0, -DB[1]]]); o = O + (-900.) * NB + 250. * DB; meta.update(iu=[NB[0], -NB[1], float(-(o @ NB))], iv=[DB[0], -DB[1], float(-(o @ DB))])
# ---- pieces
C = 200.; pieces = []; blob = []; off = 0
def add(a):
    global off
    b = a.tobytes(); blob.append(b); r = [off, len(a)]; off += len(b); return r
for n in NAMES:
    P, N, U, K, Cc, T = (g[n + '_' + x] for x in 'pnukct'); a = sky(P.astype('f8'), N.astype('f8'), top, dirs) if n in ('mass', 'mid', 'near', 'deck') else np.ones(len(P), 'f4')
    if n in ('mass', 'mid'): a = a * (1 - .35 * np.exp(-np.maximum(P[:, 2] - H0, 0) / 2.5))
    m = P[T].mean(1); key = np.floor(m[:, :2] / C).astype(int) if n not in ('water', 'train0', 'train1', 'wheel') else np.zeros((len(T), 2), int); q = G(P); nn = GN(N); col = np.c_[np.clip(Cc, 0, 1), a]
    for kk in np.unique(key, axis=0):
        t = T[(key == kk).all(1)]; ids, inv = np.unique(t, return_inverse=True); pieces.append(dict(n=n, c=kk.tolist(), p=add(q[ids].astype('<f4')), nn=add(nn[ids].astype('<f4')), u=add(U[ids].astype('<f4')), k=add(K[ids].astype('<f4')), col=add((col[ids] * 255).round().astype(np.uint8)), t=add(inv.reshape(-1, 3)[:, ::-1].astype('<i4'))))
open(D + '/geo.bin', 'wb').write(b''.join(blob)); tq = G(T_[:, :3]); tall = np.c_[T_[:, 3], tq, rng.integers(0, 16, len(T_)), T_[:, 4], T_[:, 4] * rng.uniform(.92, 1.1, len(T_)), T_[:, 5] * 2 + rng.random(len(T_))]; lit = sunward(np.c_[T_[:, :2], T_[:, 2] + 7 * T_[:, 4]]); i = np.clip(lit[:, :2].astype(int), 0, W - 1); Z2 = np.zeros((W, W), 'f4')
for n in ('mass',): raster(sunward(g[n + '_p']), g[n + '_t'], W, W, Z2)
sunny = (lit[:, 2] > Z2[i[:, 1], i[:, 0]] - .002).astype(float); meta['trees'] = np.c_[tall, sunny].round(3).ravel().tolist(); meta['pieces'] = pieces; sol = []
for r, a, b in plan['solid']: q = G(np.c_[np.array(r), np.zeros(len(r))]); sol.append(dict(r=q[:, [0, 2]].round(2).ravel().tolist(), a=a, b=b))
meta['solid'] = sol; meta['lamps'] = G(np.array([(u, v, H0 + h) for u, v, h in plan['lamps']])).round(2).ravel().tolist(); json.dump(meta, open(D + '/core.json', 'w')); print('pieces', len(pieces), 'MB', off / 1e6, 'sunny trees', int(sunny.sum()), 'mean sky ground', base.mean().round(2))
