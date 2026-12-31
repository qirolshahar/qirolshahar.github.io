# The flat land north of the city bent to the edge of the strip along the station road (its streets widen from version to
# version): python3 meet_strip.py NET.json NET.bin ROAD.json LAND.dat NORTH.dat OUTDIR   (LAND, NORTH as gen_north.py made them)
import json, sys, numpy as np, shapely
from scipy.spatial import cKDTree
from scipy import ndimage
nj, nb, rj, lf, nf, out = sys.argv[1:7]
n = json.load(open(nj)); N = n['north']; L = n['land']; raw = open(nb, 'rb').read(); c = L['nx'] * L['nz']
a = n['area']; SH = np.frombuffer(raw, '<f4', N['nx'] * N['nz'], c * 4 + 2 * int(a[2] - a[0]) * int(a[3] - a[1])).reshape(N['nz'], N['nx'])
def samp(g, x0, z0, st, x, z):
    u = np.clip((x - x0) / st, 0, g.shape[1] - 1.001); v = np.clip((z - z0) / st, 0, g.shape[0] - 1.001); i = u.astype(int); j = v.astype(int); u = u - i; v = v - j
    return np.where(u + v < 1, g[j, i] + (g[j, i+1] - g[j, i]) * u + (g[j+1, i] - g[j, i]) * v, g[j+1, i+1] + (g[j+1, i] - g[j+1, i+1]) * (1-u) + (g[j, i+1] - g[j+1, i+1]) * (1-v))
R = json.load(open(rj)); q = R['north']; l = R['land']
ring = np.array(N['ring']).reshape(-1, 2); poly = shapely.Polygon(ring, [np.array(h).reshape(-1, 2) for h in N.get('pockets', [])]); line = poly.boundary
ls = list(line.geoms) if line.geom_type.startswith('Multi') else [line]
rp = np.concatenate([[k.interpolate(s).coords[0] for s in np.arange(0, k.length, 6.0)] for k in ls]); rh = samp(SH, N['x0'], N['z0'], N['step'], rp[:, 0], rp[:, 1])
fr = R.get('fresh', 0)      # (the road's first piece lies at a new height, cut_spur.py: the land goes along with it)
road = np.concatenate([np.array(R[k]['line']).reshape(-1, 3)[fr if k == 'spur' else 0:, [0, 2]] for k in ('spur', 'loop')]) + [R['at'][0], R['at'][2]]; rt = cKDTree(road)
if fr:
    q_ = np.array(R['spur']['line']).reshape(-1, 3)[6:fr:6] + R['at']; t_ = np.gradient(q_[:, [0, 2]], axis=0); t_ /= np.hypot(*t_.T)[:, None]
    for o in (-14, 0, 14): rp = np.concatenate([rp, q_[:, [0, 2]] + np.c_[-t_[:, 1], t_[:, 0]] * o]); rh = np.r_[rh, q_[:, 1] - .12]
tree = cKDTree(rp)
def bend(X, Z, old, low):
    p = np.c_[X.ravel(), Z.ravel()]; d, i = tree.query(p, k=24); w = 1 / (d + 3) ** 2; E = (rh[i] * w).sum(1) / w.sum(1); d = d[:, 0]; E = np.where(d < 8, rh[i[:, 0]], E)
    ins = shapely.contains_xy(poly, p[:, 0], p[:, 1]); dl = rt.query(p)[0]
    dc = np.hypot(np.maximum(np.maximum(-1200 - p[:, 0], p[:, 0] - 1340), 0), np.maximum(-980 - p[:, 1], 0))
    lim = np.minimum(np.maximum(dl - 60, 0), np.minimum(dc, np.maximum(300 - p[:, 0], 0)))
    r = np.minimum(700, d + lim); t = np.clip(d / np.maximum(r, .01), 0, 1); W = 1 - t * t * (3 - 2 * t); W[ins] = 1
    new = old.ravel() + (E - old.ravel()) * W
    s = samp(SH, N['x0'], N['z0'], N['step'], p[:, 0], p[:, 1])
    new = np.where(ins, s, new).reshape(X.shape); ins = ins.reshape(X.shape)
    if low: new = np.where(ins, new - 0.45, new - 0.10 * W.reshape(X.shape))
    return new.astype('<f4'), ins
for f, x0, z0, st, w, h, low in ((lf, l['x'], l['z'], l['step'], l['nx'], l['nz'], True), (nf, q['x'], q['z'], 10.0, q['w'], q['h'], False)):
    old = np.fromfile(f, '<f4').reshape(int(h), int(w)); X, Z = np.meshgrid(x0 + np.arange(int(w)) * st, z0 + np.arange(int(h)) * st)
    new, ins = bend(X, Z, old, low); keep = Z >= -981; new[keep] = old[keep]
    if low:
        # (an underpass near the edge must not have the land's net in it)
        m = ndimage.minimum_filter(np.where(ins, new, 1e9), 3); new = np.where(ins & (m < 1e8) & ~keep, np.minimum(new, m + 1.5), new).astype('<f4')
    new.tofile(out + ('/land.dat' if low else '/north.dat'))
    g = np.hypot(np.gradient(new, st, axis=0), np.gradient(new, st, axis=1))[~ins]
    print('step', st, 'moved most', np.abs(new - old).max().round(1), 'slope outside 50/99/100 %', np.percentile(g, [50, 99, 100]).round(2), 'road moved', np.abs(samp(new, x0, z0, st, road[:, 0], road[:, 1]) - samp(old, x0, z0, st, road[:, 0], road[:, 1])).max().round(2))
