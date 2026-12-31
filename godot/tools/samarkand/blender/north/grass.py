# Where blades of grass stand: grass.py OUT.dat NET.json BIN_DIR... [SHIRIN.raw: bare triangles, all of them lawn (tools/shirin_lawn.gd)]
# Every square metre of lawn, and of the bare yards beside a street, with its height, its tilt and which sixteenths of it
# are really lawn. Cells of 10 m: "GRAS", count, then per cell int32 x, z, first, number and float32 base; then 8 bytes a metre.
import sys, json, numpy as np, numba as nb
from scipy.ndimage import distance_transform_edt as edt
Q = 4; CELL = 10; LAWN, YARD = 7, 8; NEAR = 9.0
net = json.load(open(sys.argv[2])); dirs = sys.argv[3:]

@nb.njit(cache=False)
def fill(T, L, H, K, x0, z0):
    h, w = H.shape
    for t in range(len(T)):
        ax, ay, az = T[t, 0]; bx, by, bz = T[t, 1]; cx, cy, cz = T[t, 2]
        d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
        if abs(d) < 1e-9: continue
        i0 = max(int(np.floor((min(ax, bx, cx) - x0) * Q)), 0); i1 = min(int(np.ceil((max(ax, bx, cx) - x0) * Q)), w)
        j0 = max(int(np.floor((min(az, bz, cz) - z0) * Q)), 0); j1 = min(int(np.ceil((max(az, bz, cz) - z0) * Q)), h)
        for j in range(j0, j1):
            z = z0 + (j + .5) / Q
            for i in range(i0, i1):
                x = x0 + (i + .5) / Q
                u = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / d; v = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / d
                if u < -1e-6 or v < -1e-6 or u + v > 1.000001: continue
                y = u * ay + v * by + (1 - u - v) * cy
                if y > H[j, i]: H[j, i] = y; K[j, i] = L[t]

cells = []; body = []; first = 0; tot = [0, 0]
fl = []
import os
for d in dirs:
    if os.path.exists(d + '/floor.json'): fl += json.load(open(d + '/floor.json')) if isinstance(json.load(open(d + '/floor.json')), list) else []
for d in dirs:
    if d.endswith('.raw'):
        T0 = np.fromfile(d, '<f4').reshape(-1, 3, 3); x0, z0 = T0[..., 0].min(), T0[..., 2].min(); x1, z1 = T0[..., 0].max(), T0[..., 2].max(); TT, LL = [T0], [np.full(len(T0), LAWN)]
    else:
        J = json.load(open(d + '/city.json')); b = np.memmap(d + '/city.bin', np.uint8, 'r'); x0, z0, x1, z1 = J['area']
        TT, LL = [], []
        for q in J['parts']:
            if q['kind'] != 'ground': continue
            g = lambda k, t, w: np.frombuffer(bytes(b[q[k][0]:q[k][0] + q[k][1]]), t).reshape(-1, w)
            P = g('p', '<f4', 3) + np.array(q['o'], 'f4'); I = g('i', '<u4' if q['i'][1] == q['nt'] * 12 else '<u2', 3); C = g('col', 'u1', 4); T = P[I]
            n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); up = np.abs(n[:, 1]) > .55 * np.linalg.norm(n, axis=1); TT.append(T[up]); LL.append(C[I[:, 0], 0][up])
    ox, oz = int(np.floor(x0 / CELL) * CELL), int(np.floor(z0 / CELL) * CELL)
    T = np.concatenate(TT); L = np.concatenate(LL); W, D = int(np.ceil((x1 - ox) / CELL)) * CELL, int(np.ceil((z1 - oz) / CELL)) * CELL
    H = np.full((D * Q, W * Q), -999., 'f4'); K = np.full((D * Q, W * Q), 255, 'u1'); fill(T.astype('f8'), L, H, K, float(ox), float(oz))
    way = np.isin(K[::Q, ::Q], (0, 1, 2, 3, 4)); dist = edt(~way)
    for l in net.get('lots', []):       # the game's own houses have floors of their own
        x, z = float(l['x']), float(l['z']); r = 16; j0, j1 = [int((z + s * r - oz) * Q) for s in (-1, 1)]; i0, i1 = [int((x + s * r - ox) * Q) for s in (-1, 1)]
        if j1 > 0 and i1 > 0: K[max(j0, 0):j1, max(i0, 0):i1][K[max(j0, 0):j1, max(i0, 0):i1] == YARD] = 255
    for f in fl:                                 # paving of the monuments
        h = np.array(f['h'], 'f4').reshape(int(f['d']), int(f['w'])) > -900; j, i = np.nonzero(h); i = ((f['x0'] + i - ox)).astype(int); j = ((f['z0'] + j - oz)).astype(int); ok = (i >= 0) & (j >= 0) & (i < W) & (j < D)
        for a in range(Q):
            for c in range(Q): K[j[ok] * Q + a, i[ok] * Q + c] = 255
    for lay in (LAWN, YARD):
        M = (K == lay).reshape(D, Q, W, Q).transpose(0, 2, 1, 3).reshape(D, W, 16)
        if lay == YARD: M = M & (dist < NEAR)[..., None]
        HH = H.reshape(D, Q, W, Q).transpose(0, 2, 1, 3).reshape(D, W, 16); num = M.sum(2); jj, ii = np.nonzero(num >= 2)
        if not len(jj): continue
        m = M[jj, ii]; h = HH[jj, ii]; n = num[jj, ii]
        bits = (m * (1 << np.arange(16))).sum(1).astype('<u2'); px = np.tile((np.arange(Q) + .5) / Q - .5, Q); pz = np.repeat((np.arange(Q) + .5) / Q - .5, Q)
        mean = (h * m).sum(1) / n; mx = (px * m).sum(1) / n; mz = (pz * m).sum(1) / n; dy = (h - mean[:, None]) * m; ux = (px - mx[:, None]) * m; uz = (pz - mz[:, None]) * m
        a, e, c = (ux * ux).sum(1) + 1e-3, (ux * uz).sum(1), (uz * uz).sum(1) + 1e-3; r, s = (ux * dy).sum(1), (uz * dy).sum(1); de = a * c - e * e
        sx = np.clip((r * c - s * e) / de, -.9, .9); sz = np.clip((s * a - r * e) / de, -.9, .9); y = mean - sx * mx - sz * mz; tot[lay == YARD] += len(y)
        ci, cj = ii // CELL, jj // CELL; o = np.lexsort((ii, jj, ci, cj)); key = cj[o].astype('i8') * 100000 + ci[o]; st = np.flatnonzero(np.r_[True, key[1:] != key[:-1]]); en = np.r_[st[1:], len(o)]
        for s_, e_ in zip(st, en):
            w = o[s_:e_]; base = float(y[w].min()); rec = np.zeros(len(w), dtype=[('x', 'u1'), ('z', 'u1'), ('m', '<u2'), ('y', '<u2'), ('sx', 'i1'), ('sz', 'i1')])
            rec['x'] = ii[w] % CELL + (128 if lay == YARD else 0); rec['z'] = jj[w] % CELL; rec['m'] = bits[w]; rec['y'] = np.clip((y[w] - base) * 500, 0, 65535); rec['sx'] = np.round(sx[w] * 127); rec['sz'] = np.round(sz[w] * 127)
            cells.append((ox + ci[w[0]] * CELL, oz + cj[w[0]] * CELL, first, len(w), base)); body.append(rec); first += len(w)
hd = np.zeros(len(cells), dtype=[('x', '<i4'), ('z', '<i4'), ('a', '<i4'), ('n', '<i4'), ('b', '<f4')]); hd[:] = cells
with open(sys.argv[1], 'wb') as f: f.write(b'GRAS'); f.write(np.array([len(cells)], '<i4').tobytes()); f.write(hd.tobytes()); f.write(np.concatenate(body).tobytes())
print('grass: cells', len(cells), 'lawn m2', tot[0], 'yard m2', tot[1], 'MB', round(os.path.getsize(sys.argv[1]) / 1e6, 1))
