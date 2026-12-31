# the cast lattice of the bridge over the railway: lattice.py OUT.webp   (red: the panels, 1.5 x 0.92 m; green: the lamps' vase, 0.5 m)
import sys, numpy as np
from PIL import Image
from scipy.spatial import cKDTree
W, H = 1024, 640; r = np.random.default_rng(4); nx, ny = 10, 6
# irregular cells, as the panels have: a jittered grid that closes on itself sideways
g = np.array([((i + .5 + (j % 2) * .5 + r.uniform(-.30, .30)) / nx, (j + .5 + r.uniform(-.27, .27)) / ny) for j in range(-1, ny + 1) for i in range(nx)]) * [1.5, .92]
g = np.concatenate([g + [k * 1.5, 0] for k in (-1, 0, 1)]); s = 2; X, Y = np.meshgrid((np.arange(W * s) + .5) / (W * s) * 1.5, (np.arange(H * s) + .5) / (H * s) * .92)
d, i = cKDTree(g).query(np.stack([X.ravel(), Y.ravel()], 1), k=2); e = ((g[i[:, 1]] - g[i[:, 0]]) / np.linalg.norm(g[i[:, 1]] - g[i[:, 0]], axis=1)[:, None]); m = (g[i[:, 0]] + g[i[:, 1]]) / 2; t = np.abs(((m - np.stack([X.ravel(), Y.ravel()], 1)) * e).sum(1)).reshape(X.shape)
a = np.clip((.0125 - t) / .0012 + .5, 0, 1); a = np.maximum(a, (np.minimum(Y, .92 - Y) < .028)); a = a.reshape(H, s, W, s).mean((1, 3))
# circles that cut one another, a small ring at each crossing
X, Y = np.meshgrid((np.arange(W * s) + .5) / (W * s) * 4, (np.arange(H * s) + .5) / (H * s) * 4); b = np.zeros_like(X)
for cx in np.arange(-1, 6, .5):
    for cy in np.arange(-1, 6, .5):
        q = np.hypot(X - cx, Y - cy); b = np.maximum(b, np.clip((.036 - np.abs(q - .5)) / .008 + .5, 0, 1))
        if (round(cx * 2) + round(cy * 2)) % 2 == 0: b = np.maximum(b, np.clip((.03 - np.abs(q - .13)) / .008 + .5, 0, 1))
b = b.reshape(H, s, W, s).mean((1, 3)); print('covered', a.mean().round(2), b.mean().round(2))
Image.fromarray(np.stack([a, b, a * 0], -1).__mul__(255).round().astype(np.uint8)).save(sys.argv[1], lossless=True, method=4)
