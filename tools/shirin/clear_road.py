# keep the roads on from the cloverleaf (loop up, bridge, Shirin's street, Shirin's ring) clear in solid.dat:
# nothing of the model's own may stand in the car's way where the drawn road runs
import json, sys, numpy as np
from scipy.spatial import cKDTree
road = json.load(open(sys.argv[1])); path = sys.argv[2]
OX, OZ, Y0 = road['origin'][0], road['origin'][1], road['y0']
allg = np.fromfile(path, np.float32).reshape(-1, 3, 3)
L = [np.array(road['spur']['line']).reshape(-1, 3)[road['ground_end']:], np.array(road['loop']['line']).reshape(-1, 3)]
H = [np.array(road['spur']['half'])[road['ground_end']:] if 'half' in road['spur'] else np.full(len(L[0]), 6.0),
     np.array(road['loop']['half'])]
bad = np.zeros(len(allg), bool)
for l, h in zip(L, H):
    rl = np.c_[l[:, 0] - OX, l[:, 1] - Y0, l[:, 2] - OZ]
    T = cKDTree(rl[:, [0, 2]])
    for k in range(4):                     # centre and corners: a long wall crosses with its middle far away
        p = allg.mean(1) if k == 3 else allg[:, k]
        dd, ii = T.query(p[:, [0, 2]])
        lo = allg[:, :, 1].min(1) - rl[ii, 1]
        hi = allg[:, :, 1].max(1) - rl[ii, 1]
        hw = h[np.minimum(ii, len(h) - 1)] + 1.0
        bad |= (dd < hw) & (hi > 0.25) & (lo < 4.5)
print('cleared over the roads', int(bad.sum()), 'of', len(allg))
allg[~bad].astype(np.float32).tofile(path)
