# Shirin's centre as in the project's film: island park and lagoon, the axis park with its orange walk, the avenue with the raised
# line and the domed station, the round park with the S, the glass skyline with the golden tower, white quarters on both sides.
# Frame: u right (east-south-east), v north from the river's bank, h metres above the plain (game y = h - 66).
import sys, json, math, random, numpy as np, shapely
from shapely.geometry import Polygon, LineString, Point, box, MultiPolygon
from shapely.ops import unary_union
from shapely import affinity as AF
random.seed(5); R = random.Random(5)
H0 = 2.46                                                        # the plateau the streets lie on
SUN = np.array([0.6862, 0.6293, 0.3649])                          # game axes
DB = np.array([180., 700.]) / math.hypot(180, 700); NB = np.array([DB[1], -DB[0]])
O = np.array([3809.74 - 342.8, -6769.3 + 5361.97]); O = np.array([(67.01045 - 66.966) * 85707.86 - 342.8, -6769.3 - ((39.653 - 39.70178) * 110990 + 52.0)])
def en(u, v): s = u - 900.; t = v + 250.; return O[0] + s * NB[0] + t * DB[0], O[1] + s * NB[1] + t * DB[1]
# ---------------------------------------------------------------- shapes in the plan
def ell(cx, cy, a, b, n=48, rot=0): 
    t = np.linspace(0, 2 * math.pi, n, endpoint=False); p = np.c_[a * np.cos(t), b * np.sin(t)]
    c, s = math.cos(rot), math.sin(rot); return Polygon(np.c_[cx + p[:, 0] * c - p[:, 1] * s, cy + p[:, 0] * s + p[:, 1] * c])
def sup(cx, cy, a, b, e=4., n=48, rot=0):                        # a rectangle with round corners
    t = np.linspace(0, 2 * math.pi, n, endpoint=False) + math.pi / n; k = (np.abs(np.cos(t)) ** e + np.abs(np.sin(t)) ** e) ** (-1 / e)
    p = np.c_[a * k * np.cos(t), b * k * np.sin(t)]; c, s = math.cos(rot), math.sin(rot); return Polygon(np.c_[cx + p[:, 0] * c - p[:, 1] * s, cy + p[:, 0] * s + p[:, 1] * c])
def rect(cx, cy, w, d, rot=0): return AF.rotate(box(cx - w / 2, cy - d / 2, cx + w / 2, cy + d / 2), rot, use_radians=True)
def cat(pts, n=10, closed=False):                                   # a smooth curve through points
    P = np.array(pts, float); m = len(P); out = []
    for i in range(m if closed else m - 1):
        a, b, c, d = (P[(i + k) % m] if closed else P[min(max(i + k, 0), m - 1)] for k in (-1, 0, 1, 2))
        for t in np.arange(n) / n: out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(P[-1])
    return np.array(out)
def way(pts, w, n=10): return LineString(cat(pts, n)).buffer(w / 2, cap_style=2, join_style=1)
def polys(g):
    if g.is_empty: return []
    return [p for p in (g.geoms if hasattr(g, 'geoms') else [g]) if p.geom_type == 'Polygon' and p.area > .05]
# ---------------------------------------------------------------- meshes: sheets by name, each a list of (pos, normal, uv, uv2, col, tri)
SH = {}
def put(name, P, N, UV, k, tri, tint=(1., 1., 1.), seed=0.):
    P = np.asarray(P, float); n = len(P)
    if n == 0: return
    SH.setdefault(name, []).append((P, np.broadcast_to(np.asarray(N, float), (n, 3)), np.asarray(UV, float), np.tile([k + .5, seed], (n, 1)), np.tile([*tint], (n, 1)), np.asarray(tri, np.int64).reshape(-1, 3)))
def flat(name, g, h, k, tint=(1, 1, 1), up=True, seed=0., grid=0):
    for p in polys(g):
        ps = [p]
        if grid:
            a = p.bounds; ps = [q for x in np.arange(math.floor(a[0] / grid) * grid, a[2], grid) for y in np.arange(math.floor(a[1] / grid) * grid, a[3], grid) for q in polys(p.intersection(box(x, y, x + grid, y + grid)))]
        for q in ps:
            t = [np.array(z.exterior.coords)[:3] for z in shapely.constrained_delaunay_triangles(q).geoms]
            if not t: continue
            V = np.concatenate(t); e1 = V[1::3] - V[0::3]; e2 = V[2::3] - V[0::3]; d = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]; T = np.arange(len(V)).reshape(-1, 3)
            flip = (d < 0) == up; T[flip] = T[flip][:, ::-1]
            V, inv = np.unique(V.round(3), axis=0, return_inverse=True); T = inv.ravel()[T]
            z = h(V[:, 0], V[:, 1]) if callable(h) else np.full(len(V), h)
            put(name, np.c_[V, z], (0, 0, 1 if up else -1), V, k, T, tint, seed)
def walls(name, ring, h0, h1, k, tint=(1, 1, 1), seed=0., cu=9., ch=14., smooth=True, closed=True, out=1, u0=0., top=None):
    """an upright sheet along a line of points (counter-clockwise = facing out); smooth where the corner is slight"""
    P = np.array(ring, float)
    if closed and np.allclose(P[0], P[-1]): P = P[:-1]
    n = len(P); m = n if closed else n - 1; Q = P[(np.arange(m) + 1) % n]; D = Q - P[:m]; L = np.hypot(*D.T); ok = L > 1e-4; N = np.c_[D[:, 1], -D[:, 0]] / np.maximum(L, 1e-6)[:, None] * out
    S = np.r_[0, np.cumsum(L)] + u0; nh = max(1, int(math.ceil((h1 - h0) / ch))); hs = np.linspace(h0, h1, nh + 1)
    def nn(i, j):
        a, b = N[i % m] if closed or 0 <= i < m else N[j % m], N[j % m]
        if smooth and a @ b > .80: c = a + b; return c / np.hypot(*c)
        return b
    VP, VN, VU, T = [], [], [], []
    for i in range(m):
        if not ok[i]: continue
        q = max(1, int(math.ceil(L[i] / cu))); n0 = nn(i - 1, i) if closed or i else N[i]; n1 = nn(i + 1, i) if closed or i < m - 1 else N[i]; b = len(VP)
        for a in range(q + 1):
            t = a / q; p = P[i] + D[i] * t; nv = n0 * (1 - t) + n1 * t if q == 1 else (n0 if a == 0 else n1 if a == q else N[i])
            for h in hs:
                hh = h if top is None else h0 + (h - h0) * (top(p[0], p[1]) - h0) / (h1 - h0)
                VP.append((p[0], p[1], hh)); VN.append((nv[0], nv[1], 0)); VU.append((S[i] + L[i] * t, hh - h0))
        for a in range(q):
            for c in range(nh):
                x = b + a * (nh + 1) + c; y = x + nh + 1
                T += [(x, y, y + 1), (x, y + 1, x + 1)] if out > 0 else [(x, y + 1, y), (x, x + 1, y + 1)]
    put(name, VP, VN, VU, k, T, tint, seed)
def rings(p): p = shapely.geometry.polygon.orient(p); return [p.exterior.coords] + [i.coords for i in p.interiors]
SOLID = []; ROOFS = []                                           # what one runs into: (polygon, h0, h1)
def block(g, h0, h1, k, tint=(1, 1, 1), roof=7, name='mass', solid=True, seed=None, smooth=True, rt=(1, 1, 1), parapet=0., cu=9., ch=14.):
    for p in polys(g):
        s = R.random() if seed is None else seed
        for r in rings(p): walls(name, r, h0, h1, k, tint, s, smooth=smooth, cu=cu, ch=ch)
        if roof is not None:
            flat(name, p.buffer(-.35) if parapet else p, h1 - parapet, roof, rt, seed=s)
            if parapet:
                for r in rings(p.buffer(-.35)): walls(name, r, h1 - parapet, h1, 0, rt, s, out=-1, smooth=smooth)
                flat(name, p.difference(p.buffer(-.35)), h1, 0, rt, seed=s)
        if solid: SOLID.append((p, h0, h1))
def plate(g, h0, h1, k=0, tint=(1, 1, 1), name='near', smooth=True, under=True):
    for p in polys(g):
        for r in rings(p): walls(name, r, h0, h1, k, tint, .3, smooth=smooth, cu=60, ch=60)
        flat(name, p, h1, k, tint, seed=.3)
        if under: flat(name, p, h0, k, tint, up=False, seed=.3)
def bands(p, h0, h1, fl, out, th, tint=(1, 1, 1), first=1, every=1, name='near'):
    """white edges of the floors, standing out from the glass"""
    o = p.buffer(out, join_style=1); g = o.difference(p.buffer(-.05)); i = first
    while h0 + i * fl <= h1 + .1:
        plate(g, h0 + i * fl - th, h0 + i * fl, 0, tint, name); i += every
def fins(p, h0, h1, bay, out, w, tint=(1, 1, 1), name='near'):
    r = np.array(shapely.geometry.polygon.orient(p).exterior.coords); L = LineString(r); n = int(L.length / bay)
    for i in range(n):
        d = L.length * (i + .5) / n; a = np.array(L.interpolate(d).coords[0]); b = np.array(L.interpolate((d + .2) % L.length).coords[0]); t = (b - a) / max(np.hypot(*(b - a)), 1e-6); m = np.array([t[1], -t[0]])
        q = [a - t * w / 2, a - t * w / 2 + m * out, a + t * w / 2 + m * out, a + t * w / 2]
        walls(name, q[::-1] if Polygon(q).exterior.is_ccw is False else q, h0, h1, 0, tint, .3, smooth=False, closed=False, cu=99, ch=99)
def stick(name, a, b, r, k=0, tint=(1, 1, 1), n=6, r2=None):
    a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L; x = np.cross(d, [0, 0, 1.] if abs(d[2]) < .9 else [1., 0, 0]); x /= np.linalg.norm(x); y = np.cross(d, x)
    t = np.linspace(0, 2 * math.pi, n + 1); c = np.cos(t)[:, None] * x + np.sin(t)[:, None] * y; r2 = r if r2 is None else r2
    P = np.concatenate([a + c * r, b + c * r2]); i = np.arange(n); m = n + 1
    put(name, P, np.concatenate([c, c]), np.c_[np.tile(t * r, 2), np.repeat([0, L], m)], k, np.concatenate([np.c_[i, i + m + 1, i + 1], np.c_[i, i + m, i + m + 1]])[:, ::-1], tint, .3)
def loft(name, secs, k, tint=(1, 1, 1), seed=.5, closed=True, flip=False, tops=None):
    """a skin over sections [(n,3)] with the same number of points each"""
    S = np.array(secs, float); m, n = S.shape[:2]; 
    if closed: S = np.concatenate([S, S[:, :1]], 1); n += 1
    dv = np.gradient(S, axis=0); du = np.gradient(S, axis=1)
    if closed: du[:, 0] = du[:, -1] = (S[:, 1] - S[:, -2]) / 2
    N = np.cross(du, dv); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    if flip: N = -N
    u = np.concatenate([np.zeros((m, 1)), np.cumsum(np.linalg.norm(np.diff(S, axis=1), axis=2), 1)], 1); u = np.tile(u[m // 3], (m, 1)); I = np.arange(m * n).reshape(m, n)
    a, b, c, d = I[:-1, :-1].ravel(), I[:-1, 1:].ravel(), I[1:, 1:].ravel(), I[1:, :-1].ravel(); T = np.concatenate([np.c_[a, b, c], np.c_[a, c, d]])
    put(name, S.reshape(-1, 3), N.reshape(-1, 3), np.c_[u.ravel(), (S[..., 2] - S[0, :, 2].min()).ravel()], k, T[:, ::-1] if flip else T, tint, seed)
# ---------------------------------------------------------------- styles: 0 white panel, 1 banded glass, 2 white grid flats, 3 dark slab, 4 curtain wall, 5 gold lattice, 6 silver fins,
# 7 roof, 8 lit loggia, 9 shop front, 10 orange deck, 11 diamond shell, 12 concrete, 13 blue glass vein, 14 metal rail
WH = (1, 1, 1); ORA = (.86, .24, .07)
GR = {}                                                       # the ground: kind -> shapes, later ones on top
ORDER = []
def lay(k, g): ORDER.append((k, g))
TREES = []; LAMPS = []                                         # (u, v, h, kind, size, autumn) ; (u, v, h of the head)
def tree(u, v, k, s=1., aut=0., h=H0): TREES.append((u, v, h + .1, k, s * {0: .5, 1: .55, 2: .46, 12: .62, 13: .7}.get(k, 1.), aut))
def lamp(u, v, h=9., name='near'):
    stick(name, (u, v, H0), (u, v, H0 + h), .09, 0, (.60, .61, .63), 5, .06); stick(name, (u - .7, v, H0 + h), (u + .7, v, H0 + h), .10, 14, (.8, .8, .8), 4); plate(box(u - .62, v - .09, u + .62, v + .09), H0 + h - .12, H0 + h - .07, 25, (1, 1, 1), smooth=False); LAMPS.append((u, v, h))
exec(open(__file__.replace('gen.py', 'plan.py')).read())
# ---------------------------------------------------------------- out
def join(name):
    q = SH[name]; o = np.cumsum([0] + [len(x[0]) for x in q]); return [np.concatenate([x[i] for x in q]) for i in range(5)] + [np.concatenate([x[5] + o[i] for i, x in enumerate(q)])]
if __name__ == '__main__':
    D = sys.argv[1]; res = {}
    for n in SH:
        P, N, U, K, C, T = join(n); res[n + '_p'] = P.astype('f4'); res[n + '_n'] = N.astype('f4'); res[n + '_u'] = U.astype('f4'); res[n + '_k'] = K.astype('f4'); res[n + '_c'] = C.astype('f4'); res[n + '_t'] = T.astype('i4'); print(n, len(P), 'corners', len(T), 'triangles')
    # the picture for the maps, 2 m a dot, lying in the world as it is; and where cars stand
    import cv2
    X0, Z0_, PW, PH = 2300., -7300., 1400, 1000; im = np.zeros((PH, PW, 4), np.uint8)
    def world(c): c = np.array(c); e = np.array([en(a, b) for a, b in c[:, :2]]); return np.c_[342.8 + e[:, 0], -6769.3 - e[:, 1]]
    def fill(g, col):
        for p in polys(g): cv2.fillPoly(im, [np.round((world(r) - [X0, Z0_]) / 2 * 16).astype(np.int32) for r in rings(p)], (*col[::-1], 255), cv2.LINE_AA, 4)
    fill(unary_union([land, isl, lagoon, road, built]), (50, 62, 42)); fill(unary_union([rpark, isl, promI]), (52, 82, 46)); fill(unary_union([grey, allw]), (78, 76, 70)); fill(water, (38, 76, 90)); fill(road, (120, 116, 108)); fill(paving, (128, 122, 110)); fill(built, (92, 90, 88)); fill(ofoot, (206, 98, 44)); fill(box(-560, VY - 4, 530, VY + 4), (170, 168, 165))
    cv2.imwrite(D + '/map.png', im); sp = []
    def spot(u, v, du, dv, gap=1.):
        if R.random() < gap and not corr.buffer(2).contains(Point(u, v)) and not in_junction(u, v, 13.) and u < 470: a = world([(u, v), (u + du, v + dv)]); d = a[1] - a[0]; sp.append([round(a[0, 0], 2), round(a[0, 1], 2), round(math.atan2(d[0], d[1]), 4)])
    for u in np.arange(-528, 508, 6.6):
        for v, d, k in ((385.4, 1, .55), (420.6, -1, .55), (665.2, 1, .4), (742.8, -1, .4), (1051.4, 1, .6), (1069.6, -1, .6), (1207.4, 1, .5)): spot(u, v, d, 0, k)
    for v in np.r_[np.arange(436, 652, 6.6), np.arange(760, 1040, 6.6)]:
        for u, d in ((-360.6, -1), (-343.4, 1), (343.4, -1), (360.6, 1)): spot(u, v, 0, d, .5)
    for u, v, du, dv in MORE_SP: a = world([(u, v), (u + du, v + dv)]); d = a[1] - a[0]; sp.append([round(a[0, 0], 2), round(a[0, 1], 2), round(math.atan2(d[0], d[1]), 4)])
    json.dump(dict(y=H0 - 66., spots=sp), open(D + '/spots.json', 'w')); print('spots', len(sp))
    exec(open(__file__.replace('gen.py', 'things.py')).read())
    np.savez(D + '/geo.npz', **res); json.dump(dict(trees=TREES, lamps=LAMPS, solid=[(list(map(list, np.array(p.exterior.coords).round(2))), a, b) for p, a, b in SOLID]), open(D + '/plan.json', 'w'), default=float); print('trees', len(TREES), 'lamps', len(LAMPS), 'solids', len(SOLID))
