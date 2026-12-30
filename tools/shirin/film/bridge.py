"""The road bridge into Shirin, built anew on its old line (the roadway, its heights, its ramp and every place a wheel can touch stay):
segmental concrete deck on inclined webs, hammerhead piers, two upside-down-Y pylons with strand cables, rope railings with a wooden
handrail, galvanised guard rails, precast median barrier, lamps.  python bridge.py bridge_line.npz OUT.npz   (numpy, embreex)
Frame: x across (east +), y along (north +), h over the river's zero.  A corner carries: UV metres on its face, COLOR r material (n*16),
g tint, b what is special about it, a a number of its own; UV2 sun and sky worked out here (the walked and driven tops take them from the
picture of the deck instead)."""
import sys, math, numpy as np, time
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import bridge_frame as bf
import embreex.rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
GLB, OUT = sys.argv[1], sys.argv[2]; R = np.random.default_rng(5); t_ = time.time()
CAST, BOARD, WORN, PAVE, CEDAR, PLANK, PEBBLE, ROCK, SAND, ASPH, ASPH2, STEEL, WHITE, RUBBER, LAMP = 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 13, 14, 15
PLAIN, JOINTS, PANELS, TOP, FLOOD, RED, ROPE = 0, 1, 2, 3, 4, 5, 6            # COLOR.b * 16
HW, FW, BW2, GAP = 11.5, 14.3, 14.74, (118., 206.); Y0, Y1 = -330., 497.
L_ = np.load(GLB); V6, T6 = L_['road_V'].astype(float), L_['road_T'].astype(int); yy, zz = L_['prof'].T.astype(float)       # the ramp and the highway beneath as they were; the roadway's heights are those the wheels feel
T6 = T6[~((np.abs(V6[T6][:, :, 0]).max(1) < 11.7) & (V6[T6][:, :, 2].max(1) > .4))]
ys_ = np.unique(np.r_[np.arange(Y0, 535., 3.), 535.]); xs_ = np.linspace(-HW, HW, 5); RV = np.array([(x, y, float(np.interp(y, yy, zz))) for y in ys_ for x in xs_]); RT = np.array([q for i in range(len(ys_) - 1) for k in range(4) for q in ([i * 5 + k, i * 5 + k + 1, i * 5 + k + 6], [i * 5 + k, i * 5 + k + 6, i * 5 + k + 5])])
T6 = np.r_[T6, RT + len(V6)]; V6 = np.r_[V6, RV]
def Z(y): return np.interp(y, yy, zz)

class Part:
    def __init__(s): s.V = []; s.N = []; s.U = []; s.C = []; s.T = []; s.k = 0
    def add(s, V, N, U, T, mat, tint=1., what=PLAIN, own=None):
        V = np.asarray(V, float).reshape(-1, 3); N = np.asarray(N, float).reshape(-1, 3); U = np.asarray(U, float).reshape(-1, 2); T = np.asarray(T, int).reshape(-1, 3); n = len(V)
        if len(N) == 1: N = np.repeat(N, n, 0)
        own = R.random() if own is None else own
        C = np.zeros((n, 4)); C[:, 0] = mat * 16 / 255 + .01; C[:, 1] = np.clip(tint * .5, 0, 1); C[:, 2] = what * 16 / 255 + .01; C[:, 3] = own
        s.V.append(V); s.N.append(N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)); s.U.append(U); s.C.append(C); s.T.append(T + s.k); s.k += n
    def quad(s, a, b, c, d, mat, uv=None, n=None, **k):
        """a b c d round the face; uv: metres along ab and ad"""
        a, b, c, d = map(lambda q: np.asarray(q, float), (a, b, c, d)); N = np.cross(b - a, d - a) if n is None else np.asarray(n, float)
        w, g = np.linalg.norm(b - a), np.linalg.norm(d - a); u0, v0 = uv if uv is not None else (R.random() * 7, R.random() * 7)
        s.add([a, b, c, d], [N], [[u0, v0], [u0 + w, v0], [u0 + w, v0 + g], [u0, v0 + g]], [[0, 1, 2], [0, 2, 3]], mat, **k)
    def box(s, c, r, mat, up=None, ax=None, skip=(), **k):
        """centre, half sizes, axes (rows) """
        c = np.asarray(c, float); A = np.eye(3) if ax is None else np.asarray(ax, float)
        k.setdefault('own', R.random())
        for i in range(3):
            for sg in (-1, 1):
                if (i, sg) in skip: continue
                j, l = (i + 1) % 3, (i + 2) % 3; e = A[i] * r[i] * sg; p, q = A[j] * r[j], A[l] * r[l]
                if l == 2: s.quad(c + e - p - q, c + e + p - q, c + e + p + q, c + e - p + q, mat, n=A[i] * sg, **k)
                else: s.quad(c + e - q - p, c + e + q - p, c + e + q + p, c + e - q + p, mat, n=A[i] * sg, **k)
    def tube(s, P, r, n, mat, flat=False, caps=False, phase=0., squash=(1., 1.), up=(0, 0, 1), vlen=None, **k):
        """round (or n-sided) bar along the points P with radii r"""
        P = np.asarray(P, float); r = np.broadcast_to(np.asarray(r, float), (len(P),)); d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); up = np.asarray(up, float)
        if abs(d[0] @ up) > .95: up = np.array([1., 0, 0])
        a = np.cross(d, up); a /= np.linalg.norm(a, axis=1, keepdims=True); b = np.cross(a, d); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; k.setdefault('own', R.random())
        f = (np.arange(n + 1) + phase) / n * 2 * np.pi; per = 2 * np.pi * r.mean()
        ring = lambda i, g: P[i] + (a[i] * np.cos(g)[:, None] * squash[0] + b[i] * np.sin(g)[:, None] * squash[1]) * r[i]
        nor = lambda i, g: a[i] * np.cos(g)[:, None] / squash[0] + b[i] * np.sin(g)[:, None] / squash[1]
        if flat:
            for j in range(n):
                g = f[j:j + 2]; m = np.array([g.mean()] * 2)
                VV = np.concatenate([ring(i, g) for i in range(len(P))]); NN = np.concatenate([nor(i, m) for i in range(len(P))]); UU = np.concatenate([[[per * j / n, L[i]], [per * (j + 1) / n, L[i]]] for i in range(len(P))])
                s.add(VV, NN, UU, [q for i in range(len(P) - 1) for q in ([2 * i, 2 * i + 1, 2 * i + 3], [2 * i, 2 * i + 3, 2 * i + 2])], mat, **k)
        else:
            VV = np.concatenate([ring(i, f) for i in range(len(P))]); NN = np.concatenate([nor(i, f) for i in range(len(P))]); UU = np.concatenate([np.stack([f / 2 / np.pi * per, f * 0 + L[i]], 1) for i in range(len(P))]); w = n + 1
            s.add(VV, NN, UU, [q for i in range(len(P) - 1) for j in range(n) for q in ([i * w + j, i * w + j + 1, (i + 1) * w + j + 1], [i * w + j, (i + 1) * w + j + 1, (i + 1) * w + j])], mat, **k)
        if caps:
            for i, sg in ((0, -1), (len(P) - 1, 1)):
                q = ring(i, f[:-1]); s.add(np.r_[q, P[i][None]], [d[i] * sg], np.r_[np.stack([np.cos(f[:-1]), np.sin(f[:-1])], 1) * r[i], [[0, 0]]], [[j, (j + 1) % n, n] for j in range(n)], mat, **k)
    def strip(s, ys, x0, h0, x1, h1, mat, uscale=1., **k):
        """a band along the deck between two lines of its cross section (heights over the roadway)"""
        z = Z(ys); n = len(ys); w = math.hypot(x1 - x0, h1 - h0); A = np.stack([np.full(n, x0), ys, z + h0], 1); B = np.stack([np.full(n, x1), ys, z + h1], 1); sl = np.gradient(z, ys)
        N = np.stack([np.full(n, h1 - h0), -sl * (x1 - x0), np.full(n, -(x1 - x0))], 1) * -1; U = np.concatenate([np.stack([ys, ys * 0], 1), np.stack([ys, ys * 0 + w], 1)])
        s.add(np.concatenate([A, B]), np.concatenate([N, N]), U, [q for i in range(n - 1) for q in ([i, i + 1, n + i + 1], [i, n + i + 1, n + i])], mat, **k)
    def out(s): return [np.concatenate(q) if q else np.zeros((0, w)) for q, w in ((s.V, 3), (s.N, 3), (s.U, 2), (s.C, 4), (s.T, 3))]

PT2 = None      # the pylons: where the old ones stood
PT2, SP = [float(q) for q in L_['pylon']]; piers = L_['piers'].tolist(); lamps = [(int(a), float(b)) for a, b in L_['lamps']]
RIVER = (18., 262.)                      # the water under the bridge's own line
def ground(y): return 2.35 if y > RIVER[1] + 8 else -.4 if y < RIVER[0] - 25 else -1.2

def wire(P, X, r, mat, own, tint=1.):
    X = np.asarray(X, float); n = len(X); d = np.gradient(X, axis=0); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))]
    P.add(np.concatenate([X, X]), np.concatenate([d, d]), np.concatenate([np.stack([L, L * 0 - 1], 1), np.stack([L, L * 0 + 1], 1)]), [q for i in range(n - 1) for q in ([i, i + 1, n + i + 1], [i, n + i + 1, n + i])], mat, tint=tint, what=ROPE, own=r * 4.)
WIRE, CABLE = Part(), Part(); SOLID = []
def build(fine):
    M, F = Part(), Part(); st = 4. if fine else 26.
    ys = np.unique(np.r_[np.arange(Y0, Y1, st), Y1, GAP])
    for sg in (-1, 1):
        segs = [ys] if sg > 0 else [ys[ys <= GAP[0]], ys[ys >= GAP[1]]]
        S_ = lambda Y, a, b, c, d, m, **k: M.strip(Y, *((a * sg, b, c * sg, d) if sg > 0 else (c * sg, d, a * sg, b)), m, **k)
        for Y in segs:
            S_(Y, HW, 0, HW, .155, WORN, tint=1.0, what=JOINTS, own=.2); S_(Y, HW, .155, HW + .03, .18, WORN, tint=1.12, what=TOP, own=.2); S_(Y, HW + .03, .18, 11.8, .18, WORN, tint=1.0, what=TOP, own=.2)
            S_(Y, 11.8, .18, 14.0, .2, PAVE, tint=1.0, what=TOP, own=.4)
            S_(Y, 14.0, .2, 14.0, .43, CAST, tint=1.0, own=.3); S_(Y, 14.0, .43, 14.05, .47, CAST, tint=1.05, own=.3); S_(Y, 14.05, .47, 14.68, .47, CAST, tint=1.05, own=.3); S_(Y, 14.68, .47, BW2, .41, CAST, tint=1.05, own=.3)
            S_(Y, BW2, .41, BW2, -.38, CAST, tint=1.04, what=PANELS, own=.35); S_(Y, BW2, -.38, 14.66, -.48, CAST, tint=.9, own=.3); S_(Y, 14.66, -.48, 14.0, -.5, CAST, tint=.9, own=.3)
        S_(ys, 14.0, -.5, 11.6, -.78, CAST, tint=.92, what=JOINTS, own=.5); S_(ys, 11.6, -.78, 9.7, -1.9, CAST, tint=.96, what=JOINTS, own=.55); S_(ys, 9.7, -1.9, 0, -1.9, CAST, tint=.92, what=JOINTS, own=.6)
        # brackets under the footway, one to a cast segment
        for y in np.arange(Y0 + 4, Y1 - 2, 4.) if fine else []:
            if sg < 0 and GAP[0] - 2 < y < GAP[1] + 2: continue
            z = Z(y); p = [(13.9, -.5), (11.6, -.78), (9.95, -1.75), (10.4, -1.75), (13.9, -.72)]; w = .14
            for q in (-w, w): F.add([[a * sg, y + q, z + b] for a, b in p], [[0, q, 0]], p, [[0, 1, 4], [1, 3, 4], [1, 2, 3]], CAST, tint=.95)
            F.quad([10.4 * sg, y - w, z - 1.75], [10.4 * sg, y + w, z - 1.75], [13.9 * sg, y + w, z - .72], [13.9 * sg, y - w, z - .72], CAST, n=[.3 * sg, 0, -1], tint=.92)
        # the railing: steel posts, five ropes, a wooden handrail
        for Y in segs:
            a = np.arange(Y[0] + .6, Y[-1] - .3, 2.); X = 14.36 * sg
            if fine:
                for y in a:
                    z = Z(y); F.box([X, y, z + .49], [.09, .075, .015], STEEL, skip=((2, -1),), tint=.9, own=.5)
                    for q in (-.022, .022): F.quad([X - .05, y + q, z + .5], [X + .05, y + q, z + .5], [X + .035, y + q, z + 1.24], [X - .035, y + q, z + 1.24], STEEL, n=[0, q, 0], tint=.95, own=.5)
                    for q in (-1, 1): F.quad([X + .05 * q, y - .022, z + .5], [X + .05 * q, y + .022, z + .5], [X + .035 * q, y + .022, z + 1.24], [X + .035 * q, y - .022, z + 1.24], STEEL, n=[q, 0, 0], tint=.95, own=.5)
                yr = np.unique(np.r_[np.arange(Y[0] + .6, Y[-1] - .3, 6.), Y[-1] - .4])
                for hh in (.60, .73, .86, .99, 1.12):
                    wire(WIRE, np.stack([yr * 0 + X, yr, Z(yr) + hh], 1), .006, STEEL, 0)
            yh = np.unique(np.r_[np.arange(Y[0] + .3, Y[-1] - .2, 6. if fine else 26.), Y[-1] - .2]); M.tube(np.stack([yh * 0 + X, yh, Z(yh) + 1.275], 1), .075, 8 if fine else 4, CEDAR, squash=(1.0, .52), phase=.5, tint=.95, own=.3)
        # the guard rail along the kerb: a pressed steel wave on posts
        for Y in (segs if sg > 0 else [segs[0][segs[0] < GAP[0] - 10], segs[1]]):
            X = 11.1 * sg; W = [(.0, .46), (.045, .50), (.045, .56), (.0, .605), (.0, .635), (.045, .68), (.045, .74), (.0, .78)] if fine else [(.02, .46), (.02, .78)]
            yg = Y[(Y > Y0 + 4) & (Y < Y1 - 4)]; n = len(yg); L = len(W); P = np.concatenate([np.stack([np.full(n, X - sg * a), yg, Z(yg) + b], 1) for a, b in W]); d = np.gradient(np.array(W), axis=0) if L > 2 else np.array([[0, 1.], [0, 1.]])
            N = np.concatenate([np.repeat([[-sg * q[1], 0, q[0]]], n, 0) for q in d]); U = np.concatenate([np.stack([yg, yg * 0 + b], 1) for a, b in W]); M.add(P, N, U, [q for i in range(L - 1) for j in range(n - 1) for q in ([i * n + j, i * n + j + 1, (i + 1) * n + j + 1], [i * n + j, (i + 1) * n + j + 1, (i + 1) * n + j])], STEEL, tint=1., own=.7)
            for y in np.arange(yg[0] + 1, yg[-1], 2.) if fine else []: F.box([X + .055 * sg, y, Z(y) + .37], [.05, .03, .37], STEEL, skip=((2, -1),), tint=.92, own=.4)
    yg = np.arange(GAP[0] - 2, GAP[1] + 2.1, 4.)            # where the ramp comes in lower than the deck: the deck's edge
    for a, b in zip(yg[:-1], yg[1:]): M.quad([-HW, a, Z(a) - 1.1], [-HW, b, Z(b) - 1.1], [-HW, b, Z(b) + .0], [-HW, a, Z(a) + .0], CAST, n=[-1, 0, 0], what=JOINTS)
    for y in (Y0, Y1):        # the deck's ends
        z = Z(y); e = -1 if y == Y0 else 1; M.quad([-BW2, y, z - 1.9], [BW2, y, z - 1.9], [BW2, y, z + .41], [-BW2, y, z + .41], CAST, n=[0, e, 0])
    # precast barrier down the middle, three metres a piece
    for y in np.arange(Y0 + 20, Y1 - 5, 3.):
        if GAP[0] - 40 < y: continue        # (from the ramp on the road keeps to its painted middle: its line changes sides there)
        if not fine and int((y - Y0) / 3) % 4: continue
        l = 1.485 if fine else 5.98; yc = y + (1.5 if fine else 6.); z = Z(yc); sl = float(Z(yc + 1) - Z(yc - 1)) / 2; own = R.random(); tn = .92 + .2 * R.random(); W = [(.30, 0), (.30, .08), (.165, .33), (.085, .80), (.055, .82)]; W = W + [(-a, b) for a, b in W[::-1]]
        for (a, b), (c, d) in zip(W[:-1], W[1:]): M.quad([a, yc - l, z - sl * l + b], [a, yc + l, z + sl * l + b], [c, yc + l, z + sl * l + d], [c, yc - l, z - sl * l + d], WORN, n=[d - b, 0, a - c], tint=tn, own=own)
        for e in (-1, 1): M.add([[a, yc + e * l, z + e * sl * l + b] for a, b in W], [[0, e, 0]], W, [[0, i, i + 1] for i in range(1, len(W) - 1)], WORN, tint=tn, own=own)
    # piers
    for y in piers:
        zt = Z(y) - 1.9; zb = ground(y); wet = RIVER[0] - 6 < y < RIVER[1] + 6
        if zt - zb < 2.6: continue
        top = zt - .24; n = 22 if fine else 10; own = R.random()
        for sg in (-1, 1): M.tube([[7. * sg, y, zb - 1.5], [7. * sg, y, top - 1.9], [7. * sg, y, top - 1.35], [7. * sg, y, top - 1.05]], [1.05, 1.05, 1.18, 1.4], n, BOARD, tint=1.05, what=JOINTS, own=own)
        # the hammerhead: a beam with its ends drawn up
        a = [(10.6, top), (10.6, top - .55), (8.2, top - 1.15), (-8.2, top - 1.15), (-10.6, top - .55), (-10.6, top)]; w = 1.25
        for e in (-1, 1): M.add([[p, y + e * w, q] for p, q in a], [[0, e, 0]], a, [[0, i, i + 1] for i in range(1, 5)], CAST, tint=1., own=own, what=PLAIN)
        for (p, q), (r, s) in zip(a[:-1], a[1:]): M.quad([p, y - w, q], [p, y + w, q], [r, y + w, s], [r, y - w, s], CAST, n=[(s - q) * -1 if r > 0 or p > 0 else s - q, 0, 0] if p == r else [q - s, 0, -abs(p - r)] if p > r and (p > 8.3) else [(q - s), 0, -abs(p - r)], tint=1., own=own)
        M.quad([-10.6, y - w, top], [10.6, y - w, top], [10.6, y + w, top], [-10.6, y + w, top], CAST, n=[0, 0, 1], own=own)
        if fine:
            for x in (-8., -4., 4., 8.): F.box([x, y, top + .06], [.42, .5, .07], WORN, tint=1.1); F.box([x, y, top + .18], [.34, .42, .06], RUBBER)
        if wet:
            c = [(7. * e + 1.75 * math.cos(q), 1.75 * math.sin(q)) for e, r in ((1, np.linspace(-np.pi / 2, np.pi / 2, 9 if fine else 5)), (-1, np.linspace(np.pi / 2, 1.5 * np.pi, 9 if fine else 5))) for q in r]; L = 0.
            for i in range(len(c)):
                (a0, b0), (a1, b1) = c[i], c[(i + 1) % len(c)]; m = np.array([(b1 - b0), -(a1 - a0), 0]); e = math.hypot(a1 - a0, b1 - b0); M.quad([a0, y + b0, -1.6], [a1, y + b1, -1.6], [a1, y + b1, .62], [a0, y + b0, .62], BOARD, n=m, uv=(L, 0), own=own); L += e
                M.quad([a0, y + b0, .62], [a1, y + b1, .62], [a1 * .985, y + b1 * .93, .74], [a0 * .985, y + b0 * .93, .74], WORN, n=m / np.linalg.norm(m) + [0, 0, 1], own=own)
            M.add([[a * .985, y + b * .93, .74] for a, b in c], [[0, 0, 1]], c, [[0, i, i + 1] for i in range(1, len(c) - 1)], WORN, own=own)
    # walls of cast panels where the deck comes down to the land
    for sg in (-1, 1):
        for rng in (np.arange(Y0, piers[0] + 1, 6.), np.arange(piers[-1] - 1, Y1 + .1, 6.)):
            for a, b in zip(rng[:-1], rng[1:]):
                g0, g1 = ground(a) - .4, ground(b) - .4
                if Z(b) - 1.9 - g1 > 5.2: continue
                q = [[14.1 * sg, a, g0], [14.1 * sg, b, g1], [14.1 * sg, b, Z(b) - .5], [14.1 * sg, a, Z(a) - .5]]; M.quad(*q, CAST, n=[sg, 0, 0], uv=(a, 0), what=PANELS, tint=.98, own=.45)
    # pylons
    zd = float(Z(PT2)); n = 8
    for sg in (-1, 1):
        X = SP * sg; own = .3 + .1 * sg
        def mast(P, wx, wy, mat, tint, what):        # a bar of chamfered rectangular section
            P = np.asarray(P, float); d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); ax = np.tile([1., 0, 0], (len(P), 1)); ay = np.cross(d, ax); ay /= np.linalg.norm(ay, axis=1, keepdims=True); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
            ch = .22; sec = np.array([(1, -1 + ch), (1, 1 - ch), (1 - ch, 1), (-1 + ch, 1), (-1, 1 - ch), (-1, -1 + ch), (-1 + ch, -1), (1 - ch, -1)]); per = 0.
            for j in range(8):
                p, q = sec[j], sec[(j + 1) % 8]; A = P + ax * (p[0] * np.asarray(wx))[:, None] + ay * (p[1] * np.asarray(wy))[:, None]; B = P + ax * (q[0] * np.asarray(wx))[:, None] + ay * (q[1] * np.asarray(wy))[:, None]; m = (p + q) / 2; w = np.linalg.norm(A[0] - B[0])
                N = ax * m[0] / np.mean(wx) + ay * m[1] / np.mean(wy); K = len(P)
                M.add(np.concatenate([A, B]), np.concatenate([N, N]), np.concatenate([np.stack([L * 0 + per, L], 1), np.stack([L * 0 + per + w, L], 1)]), [t for i in range(K - 1) for t in ([i, i + 1, K + i + 1], [i, K + i + 1, K + i])], mat, tint=tint, what=what, own=own); per += w
        k = 14 if fine else 3; tp = np.array([X, PT2, zd + 17.6])
        for lg in (-1, 1): f = np.array([X, PT2 + lg * 7.5, -.2]); P = f + (tp - f) * np.linspace(0, 1, k)[:, None]; mast(P, np.linspace(1.05, .80, k), np.linspace(1.0, .74, k), CAST, 1.22, FLOOD)
        k = 16 if fine else 4; hh = np.linspace(zd + 14.6, zd + 47., k); mast(np.stack([hh * 0 + X, hh * 0 + PT2, hh], 1), np.linspace(.86, .62, k), np.linspace(1.18, .78, k), CAST, 1.22, FLOOD)
        # the tie between the legs under the deck, and the capping of the mast
        hb = zd - 3.2; r_ = 7.5 * (1 - (hb + .2) / (zd + 17.8)); M.box([X, PT2, hb], [.62, r_, .72], CAST, tint=1.15, what=FLOOD, own=own); M.box([X, PT2, zd + 47.12], [.70, .86, .14], WHITE, tint=.8)
        F.tube([[X, PT2, zd + 47.2], [X, PT2, zd + 49.6]], [.05, .015], 6, STEEL); M.box([X, PT2 + .4, zd + 47.42], [.16, .16, .18], LAMP, what=RED)
        # its foot in the river: a cap of concrete on piles, round towards the stream
        c = [(2.6 * math.cos(q) + X, PT2 + e * 9.2 + 2.6 * math.sin(q)) for e, r in ((1, np.linspace(0, np.pi, 11 if fine else 5)), (-1, np.linspace(np.pi, 2 * np.pi, 11 if fine else 5))) for q in r]; L = 0.; cc = np.array([X, PT2])
        for i in range(len(c)):
            p, q = np.array(c[i]), np.array(c[(i + 1) % len(c)]); m = np.r_[q - p, 0]; m = np.array([m[1], -m[0], 0]); e = np.linalg.norm(q - p); i1, i2 = cc + (p - cc) * [.86, .955], cc + (q - cc) * [.86, .955]
            M.quad([*p, -1.8], [*q, -1.8], [*q, .75], [*p, .75], BOARD, n=m, uv=(L, 0), own=own); M.quad([*p, .75], [*q, .75], [*i2, 1.15], [*i1, 1.15], WORN, n=m / e + [0, 0, .8], own=own); L += e
        q = [cc + (np.array(p) - cc) * [.86, .955] for p in c]; M.add([[*p, 1.15] for p in q], [[0, 0, 1]], q, [[0, i, i + 1] for i in range(1, len(c) - 1)], WORN, own=own)
        # the cables: strands in a pale sheath, a steel socket and a rubber collar at the deck
        for i in range(9):
            za = zd + 28. + i * 2.1
            for e in (-1, 1):
                far = PT2 + e * (18 + i * 15.); q = np.array([14.1 * sg, far, Z(far) + .35]); p = np.array([X - .35 * sg, PT2 + e * .75, za]); L = np.linalg.norm(p - q); k = 9 if fine else 4; s_ = np.linspace(0, 1, k); P = q + (p - q) * s_[:, None]; P[:, 2] -= 4 * L * L / 9000. * s_ * (1 - s_)
                if fine:
                    wire(CABLE, P, .095, WHITE, 0)
                    d = (P[1] - P[0]) / np.linalg.norm(P[1] - P[0]); F.tube([q - d * .1, q + d * 1.5], .165, 10, STEEL, tint=.9); F.tube([q + d * 1.5, q + d * 1.78], [.15, .12], 10, RUBBER); F.box(q + [0, 0, -.02], [.30, .42, .17], CAST, tint=1.05); d = (P[-1] - P[-2]) / np.linalg.norm(P[-1] - P[-2]); F.tube([p + d * .1, p - d * .9], .17, 8, STEEL, tint=.9)
    # lamps
    for sg, y in lamps:
        X = 13.9 * sg if abs(abs(y - PT2) % 15 - 3) > 1 or abs(y - PT2) > 142 else 13.9 * sg; z = float(Z(y)) + .19; own = R.random(); n = 10 if fine else 5; f = np.linspace(0, np.pi / 2, 7 if fine else 3)
        P = [[X, y, z], [X, y, z + 4.5], [X, y, z + 8.9]] + [[X - sg * 1.05 * (1 - math.cos(q)), y, z + 8.9 + .95 * math.sin(q)] for q in f[1:]] + [[X - sg * 1.75, y, z + 9.88]]; r = np.r_[.115, .092, .068, np.full(len(f) - 1, .055), .05]
        M.tube(P, r, n, STEEL, tint=.72, own=own, up=(0, 1, 0)); M.box([X - sg * 2.05, y, z + 9.90], [.46, .16, .045], STEEL, tint=.45, own=own, skip=((2, -1),)); M.quad([X - sg * 2.51, y - .16, z + 9.855], [X - sg * 1.59, y - .16, z + 9.855], [X - sg * 1.59, y + .16, z + 9.855], [X - sg * 2.51, y + .16, z + 9.855], LAMP, n=[0, 0, -1])
        if fine: F.box([X, y, z + .02], [.2, .2, .02], STEEL, tint=.7, skip=((2, -1),)); F.tube([[X, y, z + .02], [X, y, z + .5]], [.15, .135], 10, STEEL, tint=.6, caps=True)
    # the ramp from the highway: its two edges as they are
    E = L_['ramp']; sides = []; free = np.ones(len(E), bool)
    for s0 in (int(np.argmin(E[:, 0] - 10 * (E[:, 1] > 20))), int(np.argmin(E[:, 0] + 1000 * (E[:, 1] > 20)))):
        l = [s0]; free[s0] = False
        while True:
            d = np.linalg.norm(E[:, :2] - E[l[-1], :2], axis=1); d[~free] = 1e9; k = int(np.argmin(d))
            if d[k] > 9.: break
            l.append(k); free[k] = False
        sides.append(E[l])
    A, B = sides
    K = 90 if fine else 16
    for p, side in ((A, 1), (B, -1)):
        l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p[:, :2], axis=0), axis=1))]; x = np.linspace(0, l[-1], K); p = np.stack([np.interp(x, l, p[:, k]) for k in range(3)], 1)
        for k in (0, 1, 2): p[1:-1, k] = (p[:-2, k] + p[1:-1, k] * 2 + p[2:, k]) / 4
        d = np.gradient(p[:, :2], axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); u = np.stack([-d[:, 1] * side, d[:, 0] * side, d[:, 0] * 0], 1); Lc = x; inside = np.abs(p[:, 0]) < BW2 + .6
        if side > 0: cen = p - u * 7.7; Lm = Lc; print('ramp', np.round(p[[0, K // 2, -1]], 1).tolist(), 'length', round(x[-1], 1)) if fine else None
        SOLID.append([(p + u * -.02)[i:i + 2] for i in range(K - 1) if not (inside[i] and inside[i + 1])]) if fine else None
        W = [(-.02, 0), (-.02, .10), (.10, .34), (.17, .86), (.21, .90), (.39, .90), (.42, .86), (.42, -.42), (.30, -.55), (-2.2, -.75), (-3.4, -1.5), (-7.9, -1.5)]; up = np.array([0, 0, 1.])
        for (a, b), (c, d_) in zip(W[:-1], W[1:]):
            g0 = p[:, 2] < 3.4
            P0 = p + u * a + up * b; P1 = p + u * c + up * d_; m = u * (d_ - b) * -1 if False else (u * (b - d_) + up * (c - a)); m = -m if a >= .39 and b > d_ or b < 0 else m
            mm = np.where(True, m, m); T = [q for i in range(K - 1) if not (inside[i] and inside[i + 1]) or d_ <= -.75 for q in ([i, i + 1, K + i + 1], [i, K + i + 1, K + i])]
            if not T: continue
            w = math.hypot(c - a, d_ - b); M.add(np.concatenate([P0, P1]), np.concatenate([mm, mm]), np.concatenate([np.stack([Lc, Lc * 0], 1), np.stack([Lc, Lc * 0 + w], 1)]), T, WORN if b >= 0 and d_ >= 0 else CAST, tint=1.05 if b >= -.1 else .95, what=PANELS if a == .42 and c == .42 else JOINTS, own=.33)
        # low down the ramp stands on a bank held by the same panels
        T = [q for i in range(K - 1) if p[i, 2] < 4.6 and not inside[i] for q in ([i, i + 1, K + i + 1], [i, K + i + 1, K + i])]; P0 = p + u * .2 - up * .5; P1 = P0.copy(); P1[:, 2] = -1.2; M.add(np.concatenate([P0, P1]), np.concatenate([u, u]), np.concatenate([np.stack([Lc, P0[:, 2]], 1), np.stack([Lc, P1[:, 2]], 1)]), T, CAST, tint=.96, what=PANELS, own=.45)
    for s in np.arange(20, Lm[-1] - 60, 30.):
        c = np.array([np.interp(s, Lm, cen[:, k]) for k in range(3)])
        if c[2] < 4.6 or abs(c[0]) < 19: continue
        M.tube([[c[0], c[1], -2.], [c[0], c[1], c[2] - 3.1], [c[0], c[1], c[2] - 1.5]], [1.05, 1.05, 2.3], 18 if fine else 8, BOARD, tint=1.05, what=JOINTS)
    return M, F

def lit(P, scene, rays=40, soft=6):
    V, N, U, C, T = P; n = len(V); o = V + N * .05; mid = np.zeros((n, 3)); cnt = np.zeros(n)
    for k in range(3): np.add.at(mid, T[:, k], V[T].mean(1)); np.add.at(cnt, T[:, k], 1)
    m = mid / np.maximum(cnt, 1)[:, None]; d = m - V; L = np.linalg.norm(d, axis=1, keepdims=True); o = o + d / np.maximum(L, 1e-6) * np.minimum(L * .3, .25)      # a little inwards: a corner itself touches its neighbour
    sun = SUNB; s = np.zeros(n)
    for k in range(soft): q = sun + R.normal(size=3) * .004; q /= np.linalg.norm(q); h = scene.run(o.astype(np.float32), np.tile(q, (n, 1)).astype(np.float32)); s += h < 0
    a = np.zeros(n)
    for k in range(rays):
        q = R.normal(size=(n, 3)); q /= np.linalg.norm(q, axis=1, keepdims=True); q += N * 1.001; q /= np.linalg.norm(q, axis=1, keepdims=True); h = scene.run(o.astype(np.float32), q.astype(np.float32)); up = q[:, 2] > 0; a += np.where(h < 0, np.where(up, 1., .34), np.where(up, .12, .16))
    return np.stack([s / soft, a / rays], 1)
if 'plan' in sys.argv:
    from PIL import Image, ImageDraw; M, F = build(True); I = Image.new('RGB', (1500, 1200)); d = ImageDraw.Draw(I)
    for v_, n_, u_, c_, t in (M.out(), F.out()):
        for q in v_[t]: d.polygon([((p[0] + 300) * 4, 1150 - (p[1] - 0) * 4) for p in q], outline=tuple(int(80 + 170 * abs(x)) for x in n_[t[0]]))
    I.save(sys.argv[2] + '.png'); sys.exit()
S3 = np.array([.6862, .6293, .3649]); SUNB = np.array([S3[0] * bf.NB[0] - S3[2] * bf.NB[1], S3[0] * bf.DB[0] - S3[2] * bf.DB[1], S3[1]]); SUNB /= np.linalg.norm(SUNB); print('sun in the bridge frame', SUNB.round(3))
M, F = build(True); FM, FF = build(False); M, F, FM, WR, CB = M.out(), F.out(), FM.out(), WIRE.out(), CABLE.out(); print('triangles', len(M[4]), len(F[4]), 'far', len(FM[4]), round(time.time() - t_, 1), 's')
def scene_of(ps):
    v = []; t = []; k = 0
    for p in ps:
        keep = p[3][:, 2] * 255 // 16 != ROPE; T = p[4][keep[p[4][:, 0]]]; v.append(p[0]); t.append(T + k); k += len(p[0])
    return np.concatenate(v).astype(np.float32), np.concatenate(t).astype(np.int32)
# the roadway itself, thick (from the old mesh)
def solid(P, r=.095):      # the cables as thin three-sided bars, for their shadow
    V, T = P[0], []; n = 9; o = []
    for c in range(len(V) // (2 * n)):
        q = V[c * 2 * n:c * 2 * n + n]; d = q[-1] - q[0]; d /= np.linalg.norm(d); a = np.cross(d, [0, 0, 1.]); a /= np.linalg.norm(a); b = np.cross(a, d); k = len(o) * 3 * n; o.append(np.concatenate([q + r * (a * math.cos(f) + b * math.sin(f)) for f in (0, 2.1, 4.2)])); T += [[k + i * n + j, k + (i + 1) % 3 * n + j, k + (i + 1) % 3 * n + j + 1] for i in range(3) for j in range(n - 1)] + [[k + i * n + j, k + (i + 1) % 3 * n + j + 1, k + i * n + j + 1] for i in range(3) for j in range(n - 1)]
    return np.concatenate(o), np.array(T)
sv, st_ = scene_of([M, F]); cv, ct = solid(CB); st_ = np.r_[st_, ct + len(sv)]; sv = np.r_[sv, cv]; st_ = np.r_[st_, T6 + len(sv)]; sv = np.r_[sv, V6 - [0, 0, .02]].astype(np.float32); sc = rs.EmbreeScene(); TriangleMesh(sc, sv, st_.astype(np.int32))
out = {}
for nm, p in (('main', M), ('small', F), ('far', FM), ('wire', WR), ('cable', CB)):
    L = lit(p, sc) if nm in ('main', 'small') else lit(p, sc, 24, 3) if nm == 'far' else np.tile([1., .9], (len(p[0]), 1))
    V = bf.to_node(p[0]); N = bf.to_node(p[0] + p[1]) - V; T = p[4].astype(int); x = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); bad = (x * N[T].mean(1)).sum(1) > 0 if nm not in ('wire', 'cable') else np.zeros(len(T), bool); T[bad] = T[bad][:, ::-1]; ok = np.linalg.norm(x, axis=1) > 1e-7 if nm not in ('wire', 'cable') else np.ones(len(T), bool); T = T[ok]
    for k, a in zip('VNUCLT', (V, N, p[2], p[3], L, T)): out[f'{nm}_{k}'] = a.astype(np.int32 if k == 'T' else np.float32)
    print(nm, 'corners', len(V), 'triangles', len(T), 'sun', L[:, 0].mean().round(2), 'sky', L[:, 1].mean().round(2), round(time.time() - t_, 1), 's')
# the light on the deck: 0.125 m across, 0.25 m along
nx, ny = 240, 3328; X, Y = np.meshgrid(-15 + (np.arange(nx) + .5) * .125, Y0 - 2 + (np.arange(ny) + .5) * .25); X, Y = X.ravel(), Y.ravel(); H = Z(Y) + np.where(np.abs(X) > 11.8, .2, np.where(np.abs(X) > HW, .19, 0)) + np.where((X < 0) & (Y > 118) & (Y < 208), .3, .03); o = np.stack([X, Y, H], 1); s = np.zeros(len(o)); a = np.zeros(len(o)); n = len(o)
def many(k, spread): 
    q = SUNB + R.normal(size=(n, 3)) * spread; q /= np.linalg.norm(q, axis=1, keepdims=True); j = o + np.c_[(R.random((n, 1)) - .5) * .12, (R.random((n, 1)) - .5) * .25, np.zeros((n, 1))]; return sc.run(j.astype(np.float32), q.astype(np.float32)) < 0
for k in range(12): s += many(k, .003)
for k in range(28): q = R.normal(size=(n, 3)); q /= np.linalg.norm(q, axis=1, keepdims=True); q[:, 2] += 1.001; q /= np.linalg.norm(q, axis=1, keepdims=True); a += sc.run(o.astype(np.float32), q.astype(np.float32)) < 0
out['deck'] = (np.stack([s / 12, a / 28], 1).reshape(ny, nx, 2) * 255).astype(np.uint8); print('deck light', out['deck'].mean((0, 1)).round(0), round(time.time() - t_, 1), 's')
# and under it, on the river and the banks: half a metre a point, x -80..48, y -344..520
nx, ny = 256, 1728; X, Y = np.meshgrid(-80 + (np.arange(nx) + .5) * .5, -344 + (np.arange(ny) + .5) * .5); X, Y = X.ravel(), Y.ravel(); H = np.where(Y > 262, 2.5, np.where(Y > 18, .02, .35)) + .02; o = np.stack([X, Y, H], 1); n = len(o); s = np.zeros(n); a = np.zeros(n)
v7, t7 = scene_of([M]); keep = ~((np.abs(v7[t7][:, :, 0]).max(1) > 20) & (v7[t7][:, :, 2].max(1) < .3)); s2 = rs.EmbreeScene(); T7 = np.r_[t7[keep], T6[V6[T6][:, :, 2].min(1) > 1.6] + len(v7)]; TriangleMesh(s2, np.r_[v7, V6].astype(np.float32), T7.astype(np.int32)); sc = s2
for k in range(12): s += many(k, .006)
for k in range(28): q = R.normal(size=(n, 3)); q /= np.linalg.norm(q, axis=1, keepdims=True); q[:, 2] += 1.001; q /= np.linalg.norm(q, axis=1, keepdims=True); a += sc.run(o.astype(np.float32), q.astype(np.float32)) < 0
out['under'] = (np.stack([s / 12, a / 28], 1).reshape(ny, nx, 2) * 255).astype(np.uint8); print('under', out['under'].mean((0, 1)).round(0), round(time.time() - t_, 1), 's')

# the roadway itself, and what stops a car or a man: rails, parapets, the barrier's sides, the ramp's walls (each a sheet, felt from both sides)
d_ = np.gradient(np.interp(ys_, yy, zz), ys_); out['road_V'] = bf.to_node(RV).astype(np.float32); N = np.repeat(np.stack([d_ * 0, -d_, d_ * 0 + 1], 1), 5, 0); N /= np.linalg.norm(N, axis=1, keepdims=True); out['road_N'] = (bf.to_node(RV + N) - bf.to_node(RV)).astype(np.float32)
out['road_U'] = RV[:, :2].astype(np.float32); out['road_L'] = np.ones((len(RV), 2), np.float32); out['road_C'] = np.ones((len(RV), 4), np.float32); x = np.cross(out['road_V'][RT[:, 1]] - out['road_V'][RT[:, 0]], out['road_V'][RT[:, 2]] - out['road_V'][RT[:, 0]]); RT[x[:, 1] > 0] = RT[x[:, 1] > 0][:, ::-1]; out['road_T'] = RT.astype(np.int32)
Q = []
def sheet(x, a, b, lo, hi, st=3.):
    y = np.unique(np.r_[np.arange(a, b, st), b]); [Q.append([(x, p, Z(p) + lo), (x, q, Z(q) + lo), (x, q, Z(q) + hi), (x, p, Z(p) + hi)]) for p, q in zip(y[:-1], y[1:])]
for x in (HW - .42, 14.36): sheet(x, Y0 + 4, Y1 - 4, 0., .82 if x < 13 else 1.3); sheet(-x, Y0 + 4, GAP[0] - 12 if x < 13 else GAP[0], 0., .82 if x < 13 else 1.3); sheet(-x, GAP[1] + (2 if x < 13 else 0), Y1 - 4, 0., .82 if x < 13 else 1.3)
for a, b in ((Y0 + 20, GAP[0] - 40),):
    for x in (-.27, .27): sheet(x, a, b, 0., .82)
    y = np.unique(np.r_[np.arange(a, b, 3.), b]); [Q.append([(-.27, p, Z(p) + .82), (.27, p, Z(p) + .82), (.27, q, Z(q) + .82), (-.27, q, Z(q) + .82)]) for p, q in zip(y[:-1], y[1:])]
for l in SOLID:
    for a, b in l: Q.append([a, b, b + [0, 0, .9], a + [0, 0, .9]])
Q = np.array([[tuple(p) for p in q] for q in Q], float); out['solid'] = bf.to_node(Q[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3)).astype(np.float32); print('sheets that stop', len(Q))

np.savez_compressed(OUT, **out)
