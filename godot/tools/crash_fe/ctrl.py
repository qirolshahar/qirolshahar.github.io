# Control surface shared by all load cases: the car's skin at even resolution plus the wheels. The visible
# car follows this surface; every finite-element run is transferred onto it (transfer.py).
import numpy as np, json, sys, re
z = np.load('skin_ctrl.npz'); V, F, g = z['v'], z['f'], z['g']
M = json.load(open('r_drop/Z350_meta.json')); P = []; on = False
for l in open('r_drop/Z350_0000.rad'):
    if l.startswith('/NODE'): on = True; continue
    if on:
        if l.startswith('/'): break
        P.append([float(l[10:30]), float(l[30:50]), float(l[50:70])])
P = np.array(P); VV, FF, GG = [V], [F], [g]; n0 = len(V)
for wi, w in enumerate(('FL', 'FR', 'RL', 'RR')):
    for ti, t in enumerate(('tyre', 'rim', 'spokes')):
        q = np.array(M['faces'][f'{t}_{w}']); tri = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]); u, inv = np.unique(tri, return_inverse=True)
        VV.append(P[u - 1]); FF.append(inv.reshape(-1, 3) + n0); GG.append(np.full(len(tri), 20 + wi * 3 + ti)); n0 += len(u)
V, F, g = np.vstack(VV), np.vstack(FF), np.concatenate(GG)
used = np.unique(F); r = np.full(len(V), -1); r[used] = np.arange(len(used)); V, F = V[used], r[F]
ng = np.zeros(len(V), int); 
for k in range(3): ng[F[:, k]] = g
np.savez_compressed('ctrl.npz', v=V.astype(np.float32), f=F.astype(np.int32), g=g.astype(np.int32), ng=ng.astype(np.int32)); print('control nodes', len(V), 'tris', len(F))
with open('ctrl.bin', 'wb') as f:   # for fe_bind_350z.mjs
    np.array([len(V), len(F)], np.int32).tofile(f); V.astype(np.float32).tofile(f); F.astype(np.int32).tofile(f); g.astype(np.int32).tofile(f)
