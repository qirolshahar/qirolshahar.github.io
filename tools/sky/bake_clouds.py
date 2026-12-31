"""The city's clouds, worked out once: cumulus in a layer of air over Samarkand under its fixed sun, seen from the ground.
python bake_clouds.py OUT.webp [width]   (numpy, numba, PIL)
The picture is the whole sky above the horizon: across all bearings (atan2(x, -z)), down from the zenith to the horizon with
the square of the height, so that most of it is near the horizon where one looks. R: what the sun gives the cloud, G: what the
sky gives it, B: how much of the blue it hides."""
import sys, math, time
import numpy as np
from numba import njit, prange
from PIL import Image
OUT = sys.argv[1]; W = int(sys.argv[2]) if len(sys.argv) > 2 else 4096; H = W // 4
SUN = np.array([0.6862, 0.6293, 0.3649]); SUN /= np.linalg.norm(SUN)
R = np.random.default_rng(14)

def perlin(n, f):
    """tiling gradient noise, n cells of the picture, f waves across"""
    g = R.normal(size=(f, f, f, 3)); g /= np.linalg.norm(g, axis=3, keepdims=True)
    x = np.arange(n) * f / n; i = x.astype(int); r = x - i; u = r * r * r * (r * (r * 6 - 15) + 10); o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                G = g[np.ix_((i + a) % f, (i + b) % f, (i + c) % f)]
                d = G[..., 0] * (r - a)[:, None, None] + G[..., 1] * (r - b)[None, :, None] + G[..., 2] * (r - c)[None, None, :]
                o = o + d * (u if a else 1 - u)[:, None, None] * (u if b else 1 - u)[None, :, None] * (u if c else 1 - u)[None, None, :]
    return o
def worley(n, f):
    """1 at scattered points, falling off to 0 between them: the round heads of cumulus"""
    from scipy.spatial import cKDTree
    c = np.stack(np.meshgrid(*[np.arange(f)] * 3, indexing='ij'), -1).reshape(-1, 3); p = (c + R.random(c.shape)) / f
    q = np.stack(np.meshgrid(*[np.arange(n) / n] * 3, indexing='ij'), -1).reshape(-1, 3)
    return 1 - np.clip(cKDTree(p, boxsize=1).query(q, workers=-1)[0].reshape(n, n, n) * f, 0, 1)
t0 = time.time(); N = 96
P = sum(perlin(N, f) * w for f, w in ((4, 1.), (8, .5), (16, .25))); P = (P - P.min()) / (P.max() - P.min())
Wb = worley(N, 4) * .6 + worley(N, 8) * .28 + worley(N, 16) * .12
BASE = np.clip((P - (Wb.max() - Wb) * .55), 0, 1); BASE = ((BASE - BASE.min()) / (BASE.max() - BASE.min())).astype(np.float32)
FINE = (worley(N, 6) * .55 + worley(N, 12) * .30 + worley(N, 24) * .15).astype(np.float32)
# where on the map there are clouds at all: families of them with open blue between
M = 256; g = np.fft.ifft2(np.fft.fft2(R.normal(size=(M, M))) * np.exp(-((np.minimum(np.arange(M), M - np.arange(M))[:, None] ** 2 + np.minimum(np.arange(M), M - np.arange(M))[None] ** 2) / 2 / 5.5 ** 2) ** .8)).real
WEATHER = ((g - g.mean()) / g.std()).astype(np.float32)
print('noise', round(time.time() - t0, 1), 's')

@njit(fastmath=True)
def tri(v, x, y, z):
    n = v.shape[0]; x = (x % 1.) * n; y = (y % 1.) * n; z = (z % 1.) * n
    i = int(x); j = int(y); k = int(z); a = x - i; b = y - j; c = z - k; i %= n; j %= n; k %= n; I = (i + 1) % n; J = (j + 1) % n; K = (k + 1) % n
    return ((v[i, j, k] * (1 - a) + v[I, j, k] * a) * (1 - b) + (v[i, J, k] * (1 - a) + v[I, J, k] * a) * b) * (1 - c) + ((v[i, j, K] * (1 - a) + v[I, j, K] * a) * (1 - b) + (v[i, J, K] * (1 - a) + v[I, J, K] * a) * b) * c
@njit(fastmath=True)
def bil(v, x, y):
    n = v.shape[0]; x = (x % 1.) * n; y = (y % 1.) * n; i = int(x) % n; j = int(y) % n; a = x - int(x); b = y - int(y); I = (i + 1) % n; J = (j + 1) % n
    return (v[i, j] * (1 - a) + v[I, j] * a) * (1 - b) + (v[i, J] * (1 - a) + v[I, J] * a) * b
LO, HI = 1500., 2900.
@njit(fastmath=True)
def dens(B, F, Wm, x, y, z, fine):
    """metres; how thick the cloud is there"""
    h = (y - LO) / (HI - LO)
    if h <= 0 or h >= 1: return 0.
    w = bil(Wm, x / 42000. + .37, z / 42000. + .11) * .16 + .515
    if w <= .02: return 0.
    top = .30 + .70 * min(max((w - .30) / .38, 0.), 1.)                 # the big ones tower, the small stay flat
    q = h / top
    if q >= 1: return 0.
    shape = min(q / .10, 1.) * min((1 - q) / .55, 1.)
    b = tri(B, x / 9000., y / 6000., z / 9000.) * shape
    d = (b - (1 - w)) / max(w, .05)
    if d <= 0: return 0.
    if fine:
        f = tri(F, x / 1700., y / 1500., z / 1700.) * .55 + tri(F, x / 520., y / 480., z / 520.) * .45
        e = (1 - f) * .62 * (1 - min(d * 1.1, 1.) * .70); d = (d - e) / (1 - e)
    return max(d, 0.)
@njit(parallel=True, fastmath=True)
def march(B, F, Wm, W, H, s):
    o = np.zeros((H, W, 3), np.float32)
    for j in prange(H):
        e = (1 - (j + .5) / H) ** 2 * 1.5708                                    # the row's height over the horizon
        for i in range(W):
            a = (i + .5) / W * 6.283185 - 3.141593; dx = math.sin(a) * math.cos(e); dz = -math.cos(a) * math.cos(e); dy = max(math.sin(e), .012)
            t0 = LO / dy; t1 = HI / dy
            if t0 > 70000.: continue
            t1 = min(t1, 90000.); n = int(min(44 + 60 * (1 - dy), 96)); st = (t1 - t0) / n; t = t0 + st * ((i * 7 + j * 13) % 16) / 16.
            T = 1.; L = 0.; A = 0.; c = dx * s[0] + dy * s[1] + dz * s[2]
            ph = .62 * (1 - .6 ** 2) / (1 + .36 - 1.2 * c) ** 1.5 * .5 + .38 * (1 - .09) / (1 + .09 + .6 * c) ** 1.5 + .32
            Dm = 0.; Dw = 0.
            for _ in range(n):
                x = dx * t; y = dy * t; z = dz * t; d = dens(B, F, Wm, x, y, z, True)
                if d > .003:
                    sg = d * .012; tau = 0.; l = 45.
                    for k in range(6):
                        tau += dens(B, F, Wm, x + s[0] * l, y + s[1] * l, z + s[2] * l, k < 2) * .012 * l * .8; l *= 1.75
                    # light that is scattered many times goes on deeper than the straight beam
                    sun = max(math.exp(-tau), .55 * math.exp(-tau * .28), .24 * math.exp(-tau * .07)) * (1 - .45 * math.exp(-sg * 260.))
                    h = (y - LO) / (HI - LO); amb = .42 + .58 * min(h * 1.9, 1.)
                    q = 1 - math.exp(-sg * st); L += T * q * sun * ph; A += T * q * amb; Dm += T * q * t; Dw += T * q; T *= 1 - q
                    if T < .01: break
                t += st
            al = 1 - T
            if al > .004:
                air = math.exp(-(Dm / max(Dw, 1e-5)) / 34000.)                      # far ones melt into the bright horizon
                o[j, i, 0] = L / al; o[j, i, 1] = A / al; o[j, i, 2] = al * air
    return o
C = march(BASE, FINE, WEATHER, W, H, SUN); print('clouds', round(time.time() - t0, 1), 's', 'share', round(float((C[..., 2] > .3).mean()), 2), 'sun', np.percentile(C[..., 0][C[..., 2] > .3], [5, 50, 95]).round(2))
# high above them thin ice, drawn out by the wind
@njit(parallel=True, fastmath=True)
def ice(F, Wm, W, H):
    o = np.zeros((H, W), np.float32)
    for j in prange(H):
        e = (1 - (j + .5) / H) ** 2 * 1.5708
        for i in range(W):
            a = (i + .5) / W * 6.283185 - 3.141593; dy = max(math.sin(e), .02); t = 9000. / dy; x = math.sin(a) * math.cos(e) * t; z = -math.cos(a) * math.cos(e) * t
            u = x * .82 + z * .57; v = -x * .57 + z * .82; v += 900. * bil(Wm, u / 90000., v / 90000.)
            f = 0.; am = .5; q = 1.
            for k in range(5): f += am * tri(F, u / 52000. * q + .3 * k, .17 * k + .05, v / 9000. * q); am *= .5; q *= 2.1
            m = min(max(bil(Wm, x / 160000. + .5, z / 160000.) * .5 + .45, 0.), 1.)
            o[j, i] = min(max((f - .40) * 2.6, 0.), 1.) ** 1.4 * m * math.exp(-t / 90000.) * .33
    return o
I = ice(FINE, WEATHER, W, H); b = C[..., 2]; a = b + I * (1 - b); k = np.divide(I * (1 - b), a, out=np.zeros_like(a), where=a > 1e-4)
C[..., 0] = C[..., 0] * (1 - k) + .92 * k; C[..., 1] = C[..., 1] * (1 - k) + 1. * k; C[..., 2] = a
# under the see-through parts the light must go on, or a dark seam shows where the picture is scaled
# (and far from any cloud it is plain white: a black field there would come through the packing as a thin scratch round its edge)
from scipy.ndimage import gaussian_filter
for c in (0, 1):
    w = np.clip(a * 4, 0, 1); g = (gaussian_filter(C[..., c] * w, 14, mode=('nearest', 'wrap')) + 3e-3) / (gaussian_filter(w, 14, mode=('nearest', 'wrap')) + 2e-3); C[..., c] = C[..., c] * w + g * (1 - w)
k = np.percentile(C[..., 0][b > .5], 93); print('brightest', round(float(k), 2)); C[..., 0] = np.where(I * (1 - b) > b, C[..., 0], C[..., 0] / k * 1.25) / 1.5
Image.fromarray((np.clip(C, 0, 1) * 255 + R.random(C.shape) * .99).astype(np.uint8)).save(OUT, quality=93, method=6)
import os; print('written', os.path.getsize(OUT) // 1024, 'KB', round(time.time() - t0, 1), 's')
