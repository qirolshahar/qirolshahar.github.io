# The land north of the city as it really is (flat, falling gently to the Qoradaryo) and the real road to Shirin:
# Daxbet ko'chasi -> Daxbet yo'li -> Motrid ko'chasi -> ring-road roundabout -> ring road east -> SE cloverleaf loop ->
# bridge -> V14 street -> Shirin's ring of streets.  Game coords: x east, z south, y up.
import json, math, numpy as np, sys
sys.path.insert(0, '/home/user/sc')
from frames import *
import frames as _F
_rp = _F._rp
from scipy import ndimage
OUT = sys.argv[1] if len(sys.argv) > 1 else '/home/user/sc/out'
import os; os.makedirs(OUT, exist_ok=True)
Y0 = -66.0                                   # game height of the Blender scene's zero (Shirin, river plain)
OX, OZ = 342.8, -6769.3                      # game position of the Blender scene's origin (39.71399, 66.97000)
def g2(e, n): return (OX + e, OZ - n)        # Blender east/north -> game x/z
def st2g(s, t): e, n = w(s, t); return g2(e, n)
# ---------------- terrain: 40 m grid, x -4320..3720, z -9020..-980 (row 201 = the city's edge)
G = 40.0; GX0, GZ0 = -4320.0, -9020.0; NX, NZ = 267, 202
known = np.fromfile('/home/user/sc/known.dat', np.float32).reshape(805, 800)   # 10 m, x0 -4300, z0 -9000
kx = np.arange(800) * 10 - 4300.0; kz = np.arange(805) * 10 - 9000.0
xs = GX0 + np.arange(NX) * G; zs = GZ0 + np.arange(NZ) * G
X, Zg = np.meshgrid(xs, zs)
def base(z):
    u = np.clip((-980.0 - z) / (3800.0 - 980.0), 0, 1)
    u = u * u * u * (u * (u * 6 - 15) + 10)
    return -18.9 + (Y0 - 0.3 + 18.9) * u
K = known > -9000
dist, ind = ndimage.distance_transform_edt(~K, return_indices=True)
near = known[ind[0], ind[1]]
dist *= 10.0
# sample at 40 m nodes
ii0 = ((X + 4300) / 10).round().astype(int)
ii = np.clip(ii0, 0, 799); jj = np.clip(((Zg + 9000) / 10).round().astype(int), 0, 804)
d = dist[jj, ii] + np.maximum(ii0 - 799, 0) * 10.0; kn = near[jj, ii]; isk = K[jj, ii] & (ii0 <= 799)
wgt = np.clip(d / 420.0, 0, 1); wgt = wgt * wgt * (3 - 2 * wgt)
H = kn * (1 - wgt) + base(Zg) * wgt
# relax the unknown nodes a few times so that the seams of the nearest-known field do not show as creases
fixed = isk | (Zg >= -980.0 - 1)
for _ in range(60):
    Hb = ndimage.uniform_filter(H, 3, mode='nearest')
    H = np.where(fixed, H, Hb)
# a gentle swell of the plain, none in Shirin's flat ground or by the city
rng = np.random.default_rng(7)
sw = ndimage.gaussian_filter(rng.normal(size=H.shape), 12) ; sw /= np.abs(sw).max()
fade = np.clip((d - 300) / 600, 0, 1) * np.clip((Zg + 3800) / 900.0, 0, 1)
H = H + sw * 1.4 * fade
# under the strip to the station and its edge the land lies a little lower, so that the strip's own ground is on top
H = np.where(isk & (Zg < -981), kn - 0.45, H)
H[Zg >= -981] = np.interp(xs, np.arange(int(-1200), int(1341)), np.fromfile('/home/user/sc/rim.dat', np.float32), left=np.nan, right=np.nan)[None, :].repeat((Zg >= -981).sum(0).max(), 0) if False else H[Zg >= -981]
def tri(x, z):
    """height of the 40 m grid's triangles (diagonal from (i,j) to (i+1,j+1)), as the game builds them"""
    a = (x - GX0) / G; b = (z - GZ0) / G
    i = int(np.clip(math.floor(a), 0, NX - 2)); j = int(np.clip(math.floor(b), 0, NZ - 2)); a -= i; b -= j
    h00, h10, h01, h11 = H[j, i], H[j, i + 1], H[j + 1, i], H[j + 1, i + 1]
    return h00 + (h11 - h01) * a + (h01 - h00) * b if b > a else h00 + (h10 - h00) * a + (h11 - h10) * b
# ---------------- the road up (climb): a point every metre
S = np.load('/home/user/sr/S_g.npy'); A = np.load('/home/user/sr/A_g.npy'); B = np.load('/home/user/sr/B_g.npy')
spur = json.load(open('/home/user/sc/old_road.json'))['spur']
L0 = np.array(spur['line']).reshape(-1, 3)[:, [0, 2]] + [369.0, -2105.0]
gate = np.array([421.1247, -979.4977])
def resample(P, step=1.0):
    P = np.asarray(P, float); d = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
    n = np.arange(0, d[-1], step); return np.c_[np.interp(n, d, P[:, 0]), np.interp(n, d, P[:, 1])]
def smooth(P, r):
    k = np.ones(2 * r + 1) / (2 * r + 1)
    Q = P.copy()
    for c in range(2):
        p = np.pad(P[:, c], r, mode='edge'); Q[:, c] = np.convolve(p, k, 'valid')
    Q[0] = P[0]; Q[-1] = P[-1]; return Q
pts = [gate] + list(L0[(L0[:, 1] < -1000) & (L0[:, 1] > -1100)][::10]) + list(S[S[:, 1] < -1110]) + list(A[A[:, 1] < S[-1, 1] - 15])
# the roundabout (v2: px 660,548) and the ring road (M37) east along the river past the airport to the real bridge
import frames2 as C
RAB = np.array(g2(*px(660, 548)))
pts = [p for p in pts if p[1] > RAB[1] + 40] + [RAB]
M37E = np.load('/home/user/sr2/m37_e.npy')                       # OSM z16 trace (more exact than B's east end)
Bp = [p for p in B if RAB[0] + 30 < p[0] < 2200.0] + [p for p in M37E if p[0] > 2700.0]
# leave the M37 by the real left ramp, 300 m west of the bridge, curving up onto the bridge's deck
R_S = -300.0
for i, p in enumerate(Bp):
    if C.g2st(*p)[0] > R_S - 60: break
    pts.append(p)
P = resample(pts, 2.0); P = smooth(P, 12)
kR = int(np.argmin(np.hypot(*(P - RAB).T))) + 40          # past the roundabout: the traces' jitter out (R > 150 m)
Q = smooth(smooth(P, 40), 40); wq = np.clip((np.arange(len(P)) - kR) / 60.0, 0, 1)[:, None]
P = P * (1 - wq) + Q * wq
# the M37 at the ramp's foot, on its north side (the ramp's own lane)
_m37st = np.array([C.g2st(*p) for p in M37E])
def m37_at(s_):
    return np.array([s_, float(np.interp(s_, _m37st[:, 0], _m37st[:, 1]))])
r0 = m37_at(R_S) + np.array([0.0, 9.0])
tail = []
for sv in np.linspace(R_S - 60, R_S, 13):
    q = m37_at(sv) + np.array([0.0, 9.0 * (sv - R_S + 60) / 60.0]); tail.append(np.array(C.st2g(*q)))
P = resample(list(P) + tail[1:], 1.0)
P = np.r_[P[:-400], smooth(P[-460:], 25)[60:]]
P = resample(P, 1.0)
n_ground = len(P)
# the ramp: a cubic from the M37 (heading +s) to the deck's west lanes at t 200 (heading +t), merging to the middle
p0 = r0; p3 = np.array([-9.0, 200.0])
p1 = p0 + np.array([150.0, 0.0]); p2 = p3 - np.array([0.0, 140.0])
ramp = [tuple((1 - u) ** 3 * p0 + 3 * (1 - u) ** 2 * u * p1 + 3 * (1 - u) * u * u * p2 + u ** 3 * p3) for u in np.linspace(0, 1, 120)]
deck = [(-9.0 * (1 - (lambda u: u * u * (3 - 2 * u))(min(1, (t - 200.0) / 80.0))), t) for t in np.arange(202.0, C.BT1, 2.0)]
AY, T_EDGE = C.AY, C.T_EDGE
T_SOUTH = -96.0 - AY + T_EDGE                     # Shirin's ring of streets: its south road (V14 y -96)
street = [(0.0, t) for t in np.arange(C.BT1, T_SOUTH + 0.1, 2.0)]
Pr_ = resample([C.st2g(*q) for q in ramp], 1.0)
n_ramp = len(Pr_)
Pd_ = resample([C.st2g(*q) for q in [ramp[-1]] + deck + street], 1.0)
Pu = np.r_[Pr_, Pd_[1:]]
line = np.r_[P, Pu[1:]]
n_loop = n_ramp
# heights
ys = np.zeros(len(line))
Lg = np.r_[0, np.cumsum(np.hypot(*np.diff(line, axis=0).T))]
y_foot = None
for i, p in enumerate(line):
    if i < n_ground:
        y = tri(p[0], p[1])
        ys[i] = y + 0.08 + 0.28 * np.clip((-3300.0 - p[1]) / 500.0, 0, 1)
        y_foot = ys[i]
    else:
        s_, t_ = C.g2st(p[0], p[1])
        if i < n_ground + n_ramp - 1:                                     # up the ramp
            f = (i - n_ground + 1) / (n_ramp - 1.0)
            ys[i] = y_foot + (Y0 + C.bridge_z(200.0) - y_foot) * (f * f * (3 - 2 * f))
        elif t_ < C.BT1:
            ys[i] = Y0 + C.bridge_z(t_)
        else:
            ys[i] = Y0 + C.Z + 0.1
ys = ndimage.uniform_filter1d(ys, 9, mode='nearest')
ys[:3] = ys[3]
# ---------------- Shirin's ring of streets: V14's own perimeter streets (north road y 189, east x 583, south road
# y -96, west x -612), clockwise seen from above
def v14g(x, y): return C.st2g(*C.v14_to_st(x, y))
xs4, ys4, r = (-612.0, 583.0), (-96.0, 189.0), 16.0
corner = []
for (cx, cy, a0) in [(xs4[1] - r, ys4[1] - r, 0.5), (xs4[1] - r, ys4[0] + r, 0.0), (xs4[0] + r, ys4[0] + r, -0.5), (xs4[0] + r, ys4[1] - r, -1.0)]:
    for k in range(13):
        a = (a0 - 0.5 * k / 12) * math.pi
        corner.append(v14g(cx + r * math.cos(a), cy + r * math.sin(a)))
corner.append(corner[0])
loopP = resample(corner, 1.0)
loopY = np.full(len(loopP), Y0 + C.Z + 0.1)
jg = np.array(v14g(-205.0, -96.0))
jd = np.hypot(*(loopP - jg).T); join = float(np.argmin(jd))
loopP = np.r_[loopP[int(join):], loopP[:int(join)]]; join = 0.0
def bend(Pl, closed):
    t = np.gradient(Pl, axis=0); a = np.unwrap(np.arctan2(t[:, 1], t[:, 0]))
    k = -np.gradient(a)                  # (game: x east, z south; positive to the left)
    return ndimage.uniform_filter1d(k, 15, mode='wrap' if closed else 'nearest')
def half_of(Pl, kind):
    return np.full(len(Pl), kind)
half_up = np.full(len(line), 7.0)
half_up[:30] = np.linspace(5.5, 7.0, 30)
for i in range(len(line)):
    if i >= n_ground:
        s_, t_ = C.g2st(line[i][0], line[i][1])
        half_up[i] = 7.0 if i < n_ground + n_ramp - 1 else (11.0 if t_ < C.BT1 else 7.5)
    else:
        if Lg[i] > Lg[n_ground - 1] - 5300: half_up[i] = 11.5       # the ring road (M37) is six lanes
def way(Pl, Y, closed, half):
    L = float(np.sum(np.hypot(*np.diff(np.r_[Pl, Pl[:1]] if closed else Pl, axis=0).T)))
    ln = np.c_[Pl[:, 0], Y, Pl[:, 1]].round(3).ravel().tolist()
    nsh = int(L / 2.0) + 2
    return {'line': ln, 'len': round(L, 2), 'k': bend(Pl, closed).round(5).tolist(), 'half': np.round(half, 2).tolist(), 'shade': [1.0] * (nsh * 5)}
road = {'at': [0.0, 0.0, 0.0], 'spur': way(line, ys, False, half_up), 'loop': way(loopP, loopY, True, np.full(len(loopP), 7.5)),
        'join': join, 'posts': [], 'rocks': [], 'hulls': [],
        'north': {'x': -4300.0, 'z': -9000.0, 'w': 1060, 'h': 805},
        'land': {'x': GX0, 'z': GZ0, 'nx': NX, 'nz': NZ, 'step': G},
        'ground_end': n_ground, 'deck': [int(n_ground + 4), int(n_ground + n_ramp - 1 + len([q for q in deck]) * 2 - 4)], 'ramp': [int(n_ground), int(n_ground + n_ramp - 1)], 'y0': Y0, 'origin': [OX, OZ]}
json.dump(road, open(OUT + '/road.json', 'w'), separators=(',', ':'))
H.astype(np.float32).tofile(OUT + '/land.dat')
# the 10 m heights the city reads (City.hy north of its edge): the same triangles, sampled
N10 = np.zeros((805, 1060), np.float32)
for j in range(805):
    z = -9000 + j * 10.0
    for i in range(1060):
        N10[j, i] = tri(-4300 + i * 10.0, z)
N10.tofile(OUT + '/north.dat')
print('climb', road['spur']['len'], 'm, on the ground', round(Lg[n_ground - 1]), 'loop', road['loop']['len'], 'gate y', ys[0], 'end y', ys[-1], 'H range', H.min(), H.max())
