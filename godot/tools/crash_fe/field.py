# From the crash states to the morph field: K keys evenly spaced in crush depth, each the displacement
# of every finite-element node relative to the rigid body behind the dash. Writes field.bin for
# fe_morph_350z.mjs: int32 K, int32 M, float32 depth[K], float32 X[M*3], float32 U[K][M*3].
import numpy as np, sys
d = np.load(sys.argv[1]); out = sys.argv[2]; K = int(sys.argv[3]) if len(sys.argv) > 3 else 10
t, ids, pos, cab = d['t'], d['id'], d['pos'].astype(np.float64), int(d['cab'])
ci = np.searchsorted(ids, cab)
X = pos[0]
cabd = pos[:, ci] - X[ci]                       # rigid body travel
gap = float(d['xw']) - X[:cab - 1, 0].max()
depth = np.maximum(cabd[:, 0] - gap, 0.0)
imax = int(np.argmax(depth))
print('t[ms]   ', ' '.join(f'{v*1000:6.0f}' for v in t))
print('crush[m]', ' '.join(f'{v:6.3f}' for v in depth))
print('max crush', round(depth[imax], 3), 'at', round(t[imax] * 1000), 'ms; body speed then',
      round((cabd[min(imax + 1, len(t) - 1), 0] - cabd[imax, 0]) / max(1e-9, t[min(imax + 1, len(t) - 1)] - t[imax]), 2), 'm/s')
keep = ids < cab                                # finite-element nodes, not the rigid-body masters
U = pos - X - cabd[:, None, :]
dep = depth[:imax + 1]
# monotone envelope so interpolation in depth is well defined
dep = np.maximum.accumulate(dep)
keys = np.linspace(0, dep[-1], K + 1)[1:]
Uk = []
for k in keys:
    j = int(np.searchsorted(dep, k)); j = min(max(j, 1), len(dep) - 1)
    f = 0.0 if dep[j] == dep[j - 1] else (k - dep[j - 1]) / (dep[j] - dep[j - 1])
    Uk.append((1 - f) * U[j - 1] + f * U[j])
Uk = np.array(Uk)[:, keep]
Xk = X[keep]
with open(out, 'wb') as f:
    np.array([K, len(Xk)], np.int32).tofile(f)
    keys.astype(np.float32).tofile(f); Xk.astype(np.float32).tofile(f); Uk.astype(np.float32).tofile(f)
print('keys', np.round(keys, 3), 'nodes', len(Xk), 'max |u|', round(np.abs(Uk).max(), 3))
# body travel after contact for the video (the range follows it), and the model length for scaling
import json, trimesh
sc = trimesh.load(sys.argv[4], force='scene') if len(sys.argv) > 4 else None
ml = float(sc.bounds[1][0] - sc.bounds[0][0]) if sc is not None else 4.46
json.dump(dict(t=[round(float(v), 5) for v in t], crush=[round(float(v), 4) for v in depth], model_length=round(ml, 4),
               source='OpenCourant explicit FE, 64 km/h full-width rigid barrier'), open(out.replace('.bin', '.json'), 'w'))
print('model length', round(ml, 3))
