# OpenCourant deck of the complete 350Z: skin panels, body structure, roll cage, engine, wheels with inflated
# tyres on a suspension that can break, and the crash-range load cases.
#   python3 deck.py front|side|press|drop skin_CASE.npz run/Z350 SPEED END_TIME
# Units kg, m, s. x forward, y up, z to the right; the tyres stand on y = 0.11.
import numpy as np, trimesh, sys, json
from scipy.spatial import cKDTree
case, skinf, out = sys.argv[1:4]; V0 = float(sys.argv[4]); TEND = float(sys.argv[5])
NOSE = case in ('front', 'offset', 'post', 'post_l')   # the nose folds: finer rails
GROUND = 0.108
z = np.load(skinf); SV, SF, SG, SB = z['v'], z['f'], z['g'], z['bond']
nodes, parts = [], {}
def add(P):
    i0 = len(nodes) + 1; nodes.extend(map(tuple, np.asarray(P, float))); return np.arange(i0, i0 + len(P))
def part(name, prop):
    pid = len(parts) + 1; parts[name] = dict(pid=pid, prop=prop, tri=[], quad=[], nodes=[]); return parts[name]
def quads(ids, wrapv=False):
    q = []
    for i in range(ids.shape[0] - 1):
        for j in range(ids.shape[1] - 1): q.append((ids[i, j], ids[i + 1, j], ids[i + 1, j + 1], ids[i, j + 1]))
    return q
N = lambda ids: np.array(nodes)[np.asarray(ids) - 1]

# ------------------------------------------------ skin
GN = ['shell', 'bumper', 'wing_l', 'wing_r', 'hood', 'door_l', 'door_r', 'rear', 'screen', 'glass_l', 'glass_r', 'back', 'spoiler']
sid = add(SV)
SPROP = {'bumper': 'frp', 'rear': 'frp', 'spoiler': 'frp', 'screen': 'laminated', 'glass_l': 'tempered', 'glass_r': 'tempered'}
for k, nm in enumerate(GN):
    f = SF[SG == k]
    if len(f) == 0: continue
    p = part(nm, SPROP.get(nm, 'sheet')); p['tri'] = [tuple(sid[t]) for t in f]; p['nodes'] = np.unique(sid[f])
skin = trimesh.Trimesh(SV, SF, process=False)
stree = cKDTree(SV); snode = lambda p, r: sid[stree.query_ball_point(p, r)]
used_skin = np.zeros(len(SV), bool); used_skin[np.unique(SF)] = True

# ------------------------------------------------ structure
H = 0.024 if NOSE else 0.026
def sweep(name, prop, path, a, b, h=None, up=(0, 1, 0), inside=True, amp=0.0, lam=0.1):
    """Rectangular tube along a polyline: width a sideways, height b along `up`. Kept clear of the skin."""
    h = h or H; path = np.array(path, float)
    if inside:
        c = np.array([0.0, 0.62, 0.0]); need = 0.5 * np.hypot(a, b) + 0.006
        for i in range(len(path)):
            c[0] = path[i, 0] * 0.9
            for _ in range(60):
                q, d, t = skin.nearest.on_surface(path[i:i + 1])
                out_ = np.dot(path[i] - q[0], skin.face_normals[t[0]])
                if out_ < -need: break
                path[i] += 0.004 * (c - path[i]) / np.linalg.norm(c - path[i])
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    n = max(2, int(round(L[-1] / h))) + 1; s = np.linspace(0, L[-1], n)
    C = np.stack([np.interp(s, L, path[:, k]) for k in range(3)], 1)
    T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    na, nb = max(2, int(round(a / h))), max(2, int(round(b / h)))
    per = [(-a/2 + a*k/na, -b/2, 0, -1) for k in range(na)] + [(a/2, -b/2 + b*k/nb, 1, 0) for k in range(nb)] + \
          [(a/2 - a*k/na, b/2, 0, 1) for k in range(na)] + [(-a/2, b/2 - b*k/nb, -1, 0) for k in range(nb)]
    P = []
    for i in range(n):
        v = np.cross(T[i], up); 
        if np.linalg.norm(v) < 1e-3: v = np.cross(T[i], (0, 0, 1))
        v /= np.linalg.norm(v); w = np.cross(v, T[i])
        for pv, pw, nv, nw in per:
            dn = amp * (1 if nv else -1) * np.cos(2 * np.pi * s[i] / lam); P.append(C[i] + v * (pv + nv * dn) + w * (pw + nw * dn))
    ids = add(P).reshape(n, len(per)); p = parts.get(name) or part(name, prop)
    p['quad'] += quads(np.hstack([ids, ids[:, :1]])); p['nodes'] = np.concatenate([np.asarray(p['nodes'], int), ids.ravel()]); return ids
def plate(name, prop, p0, u, v, Lu, Lv, h):
    p0, u, v = map(np.asarray, (p0, u, v)); nu, nv = int(round(Lu / h)) + 1, int(round(Lv / h)) + 1
    ids = add([p0 + u * Lu * i / (nu - 1) + v * Lv * j / (nv - 1) for i in range(nu) for j in range(nv)]).reshape(nu, nv)
    p = parts.get(name) or part(name, prop); p['quad'] += quads(ids); p['nodes'] = np.concatenate([np.asarray(p['nodes'], int), ids.ravel()]); return ids
X, Y, Z = np.eye(3)
m = (np.abs(SV[:, 2]) < 0.45) & (SV[:, 1] > 0.33) & (SV[:, 1] < 0.50) & (SV[:, 0] > 1.8)
x_cover = np.percentile(SV[m, 0], 5); xbf = x_cover - 0.035; xbb = xbf - 0.055; xr = xbb - 0.12
S = {}
cage_mesh = trimesh.load('../../models/vehicles/nissan_350z_2003.glb', force='scene')
Tm, gm = cage_mesh.graph['Body_42']; CV = trimesh.transform_points(cage_mesh.geometry[gm].vertices, Tm)
def cz(x, y): r = np.hypot(CV[:, 0] - x, CV[:, 1] - y); k = np.argsort(r)[:12]; return float(np.median(np.abs(CV[k, 2])))
for sz, s in ((-1, 'L'), (1, 'R')):
    Q = lambda L: [(x, y, sz * zz) for x, y, zz in L]
    S['rail' + s] = sweep('rail', 'rail', Q([(0.80, 0.40, 0.40), (xbb - 0.20, 0.40, 0.40)]), 0.10, 0.14, 0.018 if NOSE else 0.028, inside=False, amp=0.0006, lam=0.11)
    S['box' + s] = sweep('crashbox', 'crashbox', Q([(xbb - 0.20, 0.40, 0.40), (xbb, 0.40, 0.40)]), 0.10, 0.14, 0.018 if NOSE else 0.028, inside=False, amp=0.0008, lam=0.07)
    S['under' + s] = sweep('underrail', 'railm', Q([(0.80, 0.36, 0.40), (0.55, 0.27, 0.40), (-0.95, 0.27, 0.42)]), 0.08, 0.07, inside=False)
    S['sill' + s] = sweep('sill', 'sill', Q([(0.72, 0.31, 0.72), (-0.98, 0.31, 0.72)]), 0.08, 0.12)
    S['apost' + s] = sweep('apost', 'pillar', Q([(0.66, 0.36, 0.71), (0.68, 0.90, 0.68)]), 0.07, 0.08, up=(1, 0, 0))
    S['roof' + s] = sweep('roofrail', 'pillar', Q([(0.68, 0.92, 0.66), (0.45, 1.02, 0.66), (0.20, 1.18, 0.60), (-0.05, 1.29, 0.54), (-0.40, 1.32, 0.52), (-0.78, 1.26, 0.53), (-1.20, 1.12, 0.56), (-1.60, 0.98, 0.58), (-1.90, 0.88, 0.56)]), 0.055, 0.05)
    S['bpost' + s] = sweep('bpillar', 'pillar', Q([(-0.68, 0.36, 0.72), (-0.71, 0.80, 0.71), (-0.72, 1.24, 0.55)]), 0.06, 0.09, up=(1, 0, 0))
    S['apron' + s] = sweep('apron', 'apron', Q([(0.74, 0.84, 0.60), (1.80, 0.82, 0.57)]), 0.05, 0.05, 0.018 if NOSE else 0.025, amp=0.0004, lam=0.09)
    S['rrail' + s] = sweep('rearrail', 'railm', Q([(-0.92, 0.33, 0.46), (-1.15, 0.52, 0.46), (-1.55, 0.54, 0.46), (-2.00, 0.47, 0.46)]), 0.07, 0.10, 0.018 if case == 'tail' else None, inside=False)
    fl = [(0.49, 0.27), (0.49, 0.96), (-0.03, 1.235), (-0.36, 1.265), (-0.72, 1.235), (-0.81, 1.205)]
    S['cageA' + s] = sweep('cage', 'cage', [(x, y, sz * cz(x, y)) for x, y in fl], 0.036, 0.036, 0.022, up=(0.3, 0, 1), inside=False)
    fl = [(-0.49, 0.27), (-0.81, 1.205)]; S['cageB' + s] = sweep('cage', 'cage', [(x, y, sz * cz(x, y)) for x, y in fl], 0.036, 0.036, 0.022, up=(0, 0, 1), inside=False)
    fl = [(-0.83, 1.20), (-1.26, 0.81)]; S['cageC' + s] = sweep('cage', 'cage', [(x, y, sz * cz(x, y)) for x, y in fl], 0.036, 0.036, 0.022, up=(0, 0, 1), inside=False)
    S['dbeam' + s] = sweep('doorbeam', 'uhss', Q([(0.56, 0.60, 0.80), (0.0, 0.55, 0.82), (-0.60, 0.52, 0.80)]), 0.03, 0.035)
S['beam'] = sweep('beam', 'beam', [(xbb + 0.0275, 0.40, -0.66), (xbb + 0.0275, 0.40, 0.66)], 0.055, 0.12, 0.018 if NOSE else 0.028, inside=False)
S['tie'] = sweep('radsupport', 'thin', [(xr, 0.76, -0.60), (xr, 0.76, 0.60)], 0.035, 0.035, 0.0175, inside=False)
for sz, s in ((-1, 'L'), (1, 'R')): S['post' + s] = sweep('radsupport', 'thin', [(xr, 0.475, sz * 0.40), (xr, 0.735, sz * 0.40)], 0.035, 0.035, 0.0175, up=(1, 0, 0), inside=False)
S['rbeam'] = sweep('rearbeam', 'beam', [(-2.03, 0.47, -0.62), (-2.03, 0.47, 0.62)], 0.05, 0.10, inside=False)
yr = lambda x: float(SV[(np.abs(SV[:, 0] - x) < 0.05) & (np.abs(SV[:, 2]) < 0.12), 1].max())
for k, x in enumerate((-0.02, -0.42, -0.80)):
    y = yr(x) - 0.030; zr = abs(N(S['roofR'].ravel())[np.argmin(np.abs(N(S['roofR'].ravel())[:, 0] - x)), 2])
    S[f'bow{k}'] = sweep('roofbow', 'thin', [(x, y - 0.045, -zr + 0.035), (x, y - 0.012, -0.28), (x, y, 0), (x, y - 0.012, 0.28), (x, y - 0.045, zr - 0.035)], 0.05, 0.022, 0.024)
S['hoop'] = sweep('cage', 'cage', [(-0.82, 1.205, -cz(-0.82, 1.21) + 0.03), (-0.82, 1.205, cz(-0.82, 1.21) - 0.03)], 0.036, 0.036, 0.022, inside=False)
S['cbar'] = sweep('cage', 'cage', [(-0.03, 1.225, -cz(-0.03, 1.24) + 0.03), (-0.03, 1.225, cz(-0.03, 1.24) - 0.03)], 0.036, 0.036, 0.022, inside=False)
S['dash'] = sweep('dashbar', 'thin2', [(0.62, 0.78, -0.62), (0.62, 0.78, 0.62)], 0.05, 0.05, inside=False)
for k, x in enumerate((0.12, -0.40)): S[f'cross{k}'] = sweep('crossmember', 'thin2', [(x, 0.275, -0.64), (x, 0.275, 0.64)], 0.08, 0.05, inside=False)
S['sub'] = sweep('subframe', 'rail', [(1.28, 0.285, -0.44), (1.28, 0.285, 0.44)], 0.08, 0.06, inside=False)
S['rsub'] = sweep('subframe', 'rail', [(-1.36, 0.435, -0.41), (-1.36, 0.435, 0.41)], 0.08, 0.06, inside=False)
S['fw'] = plate('firewall', 'heavy', (0.775, 0.235, -0.64), Y, Z, 0.68, 1.28, 0.036)
S['floor'] = plate('floor', 'heavy', (-0.95, 0.225, -0.66), X, Z, 1.72, 1.32, 0.040)
S['bulk'] = plate('floor', 'heavy', (-0.965, 0.235, -0.60), Y, Z, 0.26, 1.20, 0.040)
S['rfloor'] = plate('floor', 'heavy', (-1.98, 0.61, -0.52), X, Z, 1.0, 1.04, 0.040)
# engine block, soft enough to yield instead of ringing
e0, e1 = np.array([1.00, 0.36, -0.24]), np.array([1.60, 0.78, 0.24])
E = trimesh.creation.box(extents=e1 - e0); E.apply_translation((e0 + e1) / 2)
nn = np.round((e1 - e0) / 0.045).astype(int); eg = {}
def enode(i, j, k):
    if (i, j, k) not in eg: eg[i, j, k] = add([e0 + (e1 - e0) * np.array([i, j, k]) / nn])[0]
    return eg[i, j, k]
p = part('engine', 'engine')
for ax in range(3):
    b, c = [(1, 2), (2, 0), (0, 1)][ax]
    for side in (0, nn[ax]):
        for i in range(nn[b]):
            for j in range(nn[c]):
                def idx(di, dj): v = [0, 0, 0]; v[ax] = side; v[b] = i + di; v[c] = j + dj; return enode(*v)
                p['quad'].append((idx(0, 0), idx(1, 0), idx(1, 1), idx(0, 1)))
p['nodes'] = np.array(sorted(eg.values()))

# ------------------------------------------------ wheels
WH = {'FL': (1.28, 0.47, -0.755, 0.19), 'FR': (1.28, 0.47, 0.755, 0.19), 'RL': (-1.36, 0.47, -0.785, 0.19), 'RR': (-1.36, 0.47, 0.785, 0.19)}
hubs = {}; tyre_parts = []
nth = 64 if case in ('press', 'drop') else 48
for w, (cx, cy, c_z, hw) in WH.items():
    so = np.sign(c_z); th = np.arange(nth) * 2 * np.pi / nth
    ring = lambda r, zz: np.stack([cx + r * np.cos(th), cy + r * np.sin(th), np.full(nth, zz)], 1)
    R = 0.285
    zs = np.linspace(-hw, hw, 11)
    bar = np.array([add(ring(R, c_z + q)) for q in zs])
    pr = part('rim_' + w, 'rim'); pr['quad'] += quads(np.hstack([bar, bar[:, :1]])); 
    disc_z = 7   # the spokes meet the barrel in the outer half
    kd = disc_z if so > 0 else 10 - disc_z
    rr = np.linspace(R, 0.06, 7); D = [bar[kd]] + [add(ring(r, c_z + zs[kd])) for r in rr[1:]]; D = np.array(D)
    pd = part('spokes_' + w, 'spokes'); pd['quad'] += quads(np.hstack([D, D[:, :1]])); pd['nodes'] = D.ravel(); pr['nodes'] = bar.ravel()
    prof = [(0.318, -hw - 0.004), (0.343, -hw + 0.006), (0.360, -hw + 0.035)] + [(0.361, q) for q in np.linspace(-hw + 0.035, hw - 0.035, 9)[1:-1]] + [(0.360, hw - 0.035), (0.343, hw - 0.006), (0.318, hw + 0.004)]
    Tt = np.array([bar[0]] + [add(ring(r, c_z + q)) for r, q in prof] + [bar[-1]])
    pt = part('tyre_' + w, 'tyre'); pt['quad'] += [q[::-1] for q in quads(np.hstack([Tt, Tt[:, :1]]))]; pt['nodes'] = np.unique(Tt); tyre_parts.append(pt['pid'])
    hz = c_z - so * 0.085
    pts = add([(cx, cy - 0.16, hz), (cx, cy + 0.15, hz), (cx - 0.13, cy - 0.05, hz), (cx + 0.13, cy - 0.05, hz)])
    hubs[w] = dict(rigid=np.concatenate([D[-1], D[-2], pts]), pts=pts)

# ------------------------------------------------ joints
P = np.array(nodes); pairs = []; springs = []     # springs: (name, prop, a, b)
def nearest(a_pos, ids, r=1.0):
    ids = np.asarray(ids); d = np.linalg.norm(P[ids - 1] - a_pos, axis=1); k = int(np.argmin(d)); return (int(ids[k]), float(d[k])) if d[k] <= r else (None, float(d[k]))
def weld(A, B, r, every=1):
    n = 0; B = np.asarray(B).ravel(); t = cKDTree(P[B - 1])
    for a in np.asarray(A).ravel()[::every]:
        d, k = t.query(P[a - 1])
        if d <= r and a != B[k]: pairs.append((int(a), int(B[k]))); n += 1
    return n
J = {}
for s in 'LR':
    J['rail-box' + s] = weld(S['rail' + s][-1], S['box' + s][0], 0.02)
    J['box-beam' + s] = weld(S['box' + s][-1], S['beam'], 0.045)
    J['rail-under' + s] = weld(S['rail' + s][0], S['under' + s][:3], 0.09)
    J['rail-fw' + s] = weld(S['rail' + s][0], S['fw'], 0.06, 2)
    J['under-sillx' + s] = weld(S['under' + s][-1], S['bulk'], 0.09, 2)
    J['under-floor' + s] = weld(S['under' + s][::3, 0], S['floor'], 0.06)
    J['apost-sill' + s] = weld(S['apost' + s][0], S['sill' + s], 0.09)
    J['apost-roof' + s] = weld(S['roof' + s][0], S['apost' + s], 0.10)
    J['apost-fw' + s] = weld(S['apost' + s][2::3, 0], S['fw'], 0.16)
    J['bpost-sill' + s] = weld(S['bpost' + s][0], S['sill' + s], 0.17)
    J['bpost-roof' + s] = weld(S['bpost' + s][-1], S['roof' + s], 0.09)
    J['apron-apost' + s] = weld(S['apron' + s][0], S['apost' + s], 0.14)
    J['rrail-bulk' + s] = weld(S['rrail' + s][0], S['bulk'], 0.08) + weld(S['rrail' + s][0], S['under' + s][-2:], 0.10, 2)
    J['rrail-beam' + s] = weld(S['rrail' + s][-1], S['rbeam'], 0.06)
    J['rrail-rfloor' + s] = weld(S['rrail' + s][4::4, 3], S['rfloor'], 0.13)
    J['sill-floor' + s] = weld(S['sill' + s][1::2, 0], S['floor'], 0.10)
    J['sill-bulk' + s] = weld(S['sill' + s][-1], S['bulk'], 0.13, 2)
    J['cage' + s] = weld(S['cageA' + s][0], S['floor'], 0.07, 2) + weld(S['cageB' + s][0], S['floor'], 0.07, 2) + weld(S['cageB' + s][-1], S['cageA' + s], 0.05) + weld(S['cageC' + s][0], S['cageA' + s], 0.06) + weld(S['cageC' + s][-1], S['rfloor'], 0.24, 2) + weld(S['cageA' + s][::9, 0], np.r_[S['roof' + s].ravel(), S['bpost' + s].ravel()], 0.06)
    J['apron-tie' + s] = weld(S['tie'][0 if s == 'L' else -1], S['apron' + s], 0.24)
    J['post-rail' + s] = weld(S['post' + s][0], np.r_[S['rail' + s].ravel(), S['box' + s].ravel()], 0.05) + weld(S['post' + s][-1], S['tie'], 0.04)
    J['sub' + s] = weld(S['sub'][0 if s == 'L' else -1], S['rail' + s], 0.09)
    J['rsub' + s] = weld(S['rsub'][0 if s == 'L' else -1], S['rrail' + s], 0.09)
    J['cross' + s] = sum(weld(S[f'cross{k}'][0 if s == 'L' else -1], S['sill' + s], 0.09) for k in (0, 1)); J['dash' + s] = weld(S['dash'][0 if s == 'L' else -1], S['apost' + s], 0.11)
    J['bows' + s] = sum(weld(S[f'bow{k}'][0 if s == 'L' else -1], S['roof' + s], 0.09) for k in range(3))
    J['cagebars' + s] = weld(S['hoop'][0 if s == 'L' else -1], S['cageA' + s], 0.07) + weld(S['cbar'][0 if s == 'L' else -1], S['cageA' + s], 0.07)
for k in (0, 1): J[f'cross-floor{k}'] = weld(S[f'cross{k}'][::3, 0], S['floor'], 0.06)
J['fw-floor'] = weld(S['fw'][0], S['floor'], 0.05); J['bulk-floor'] = weld(S['bulk'][0], S['floor'], 0.05); J['bulk-rfloor'] = weld(S['rfloor'][-1], S['bulk'], 0.14, 2)
J['engine'] = weld([n for n in parts['engine']['nodes'] if P[n - 1, 1] < 0.37 and abs(P[n - 1, 0] - 1.28) < 0.06], S['sub'], 0.09)
# skin on structure
frame = {k: np.unique(np.concatenate([np.asarray(S[n + s]).ravel() for n in ns for s in 'LR'])) for k, ns in {'body': ['roof', 'bpost', 'sill', 'apost'], 'front': ['apron']}.items()}
def tack(pname, struct, r, step):
    """Weld a panel to nearby structure about every `step` metres."""
    ids = np.asarray(parts[pname]['nodes']); t = cKDTree(P[np.asarray(struct) - 1]); d, k = t.query(P[ids - 1]); done = []; n = 0
    for i in np.argsort(d):
        if d[i] > r: break
        x = P[ids[i] - 1]
        if all(np.linalg.norm(x - y) > step for y in done): pairs.append((int(ids[i]), int(np.asarray(struct)[k[i]]))); done.append(x); n += 1
    return n
bows = np.concatenate([S[f'bow{k}'].ravel() for k in range(3)])
J['skin body'] = tack('shell', np.r_[frame['body'], bows, S['rrailL'].ravel(), S['rrailR'].ravel()], 0.13, 0.085)
J['skin cowl'] = tack('shell', S['apronL'].ravel(), 0.10, 0.12) + tack('shell', S['apronR'].ravel(), 0.10, 0.12)
J['screen'] = tack('screen', np.r_[S['roofL'].ravel(), S['roofR'].ravel(), S['bow0'].ravel()], 0.07, 0.09)
for s, w, d in (('L', 'wing_l', 'door_l'), ('R', 'wing_r', 'door_r')):
    J[w] = tack(w, np.r_[S['apron' + s].ravel()], 0.16, 0.14) + tack(w, np.r_[S['apost' + s].ravel(), S['sill' + s].ravel()], 0.17, 0.12)
    J['beam-' + d] = weld(S['dbeam' + s][0], parts[d]['nodes'], 0.09, 2) + weld(S['dbeam' + s][-1], parts[d]['nodes'], 0.09, 2) + weld(S['dbeam' + s][8:-6:7, 0], parts[d]['nodes'], 0.07)
    side = np.sign(-1 if s == 'L' else 1)
    for y in (0.46, 0.74):
        a, da = nearest(np.array([0.58, y, side * 0.80]), parts[d]['nodes']); b, db = nearest(P[a - 1], S['apost' + s].ravel()); pairs.append((a, b)); J['hinge' + s + str(y)] = round(db, 3)
    a, da = nearest(np.array([-0.68, 0.68, side * 0.82]), parts[d]['nodes']); b, db = nearest(P[a - 1], S['bpost' + s].ravel()); pairs.append((a, b)); J['latch' + s] = round(db, 3)
for zz in (-0.56, 0.56):
    a, _ = nearest(np.array([0.74, 0.96, zz]), parts['hood']['nodes']); b, db = nearest(P[a - 1], np.r_[S['apronL'].ravel(), S['apronR'].ravel(), S['apostL'].ravel(), S['apostR'].ravel()]); pairs.append((a, b)); J[f'hood hinge{zz}'] = round(db, 3)
a, _ = nearest(np.array([1.88, 0.74, 0.0]), parts['hood']['nodes']); b, db = nearest(P[a - 1], S['tie'].ravel()); pairs.append((a, b)); J['hood latch'] = round(db, 3)
if 'spoiler' in parts:
    for zz in (-0.5, -0.2, 0.2, 0.5):
        a, _ = nearest(np.array([-1.9, 0.90, zz]), parts['spoiler']['nodes']); b, db = nearest(P[a - 1], parts['shell']['nodes']); pairs.append((a, b))
# bumper covers hang on clips that tear out
def clips(cover, hold, pts, prop):
    n = []
    for q in pts:
        a, da = nearest(np.array(q), parts[cover]['nodes'])
        cand = np.concatenate([np.asarray(parts[h]['nodes']) if h in parts else np.asarray(S[h]).ravel() for h in hold])
        dd = np.linalg.norm(P[cand - 1] - P[a - 1], axis=1); ok = dd > 0.018; k = np.argmin(np.where(ok, dd, 9)); springs.append((f'{cover} clip {q}', prop, a, int(cand[k]))); n.append(round(float(dd[k]), 3))
    return n
J['bumper clips'] = clips('bumper', ['wing_l', 'wing_r', 'shell', 'hood', 'beam', 'tie'], [(1.62, 0.68, -0.80), (1.60, 0.55, -0.84), (1.62, 0.68, 0.80), (1.60, 0.55, 0.84), (1.84, 0.72, -0.52), (1.84, 0.72, 0.52), (1.97, 0.72, -0.22), (1.97, 0.72, 0.22)], 'clip') + clips('bumper', ['beam', 'railL', 'railR', 'boxL', 'boxR'], [(1.98, 0.42, -0.5), (1.98, 0.42, 0.5), (1.90, 0.26, -0.35), (1.90, 0.26, 0.35)], 'clip')
J['rear clips'] = clips('rear', ['shell', 'spoiler', 'rbeam'], [(-1.75, 0.70, -0.84), (-1.72, 0.55, -0.86), (-1.75, 0.70, 0.84), (-1.72, 0.55, 0.86), (-2.08, 0.80, -0.45), (-2.08, 0.80, 0.45), (-2.10, 0.45, -0.4), (-2.10, 0.45, 0.4)], 'clip')
# suspension: two lower links, two upper links, a toe link and a strut per wheel
for w, h in hubs.items():
    s = w[1]; f = w[0] == 'F'; cx, cy, c_z, _ = WH[w]; so = np.sign(c_z)
    rail = S[('rail' if f else 'rrail') + s].ravel(); inner = np.r_[rail, S['sub' if f else 'rsub'].ravel()]
    lo, up, toe, fr = h['pts']
    for dx in (-0.18, 0.18): b, _ = nearest(np.array([cx + dx, 0.33 if f else 0.46, so * 0.45]), inner); springs.append((f'{w} lower {dx}', 'link', int(lo), b))
    for dx in (-0.14, 0.14): b, _ = nearest(np.array([cx + dx, 0.80 if f else 0.60, so * 0.57]), S['apron' + s].ravel() if f else rail); springs.append((f'{w} upper {dx}', 'link', int(up), b))
    b, _ = nearest(np.array([cx - 0.13, 0.36 if f else 0.47, so * 0.45]), inner); springs.append((f'{w} toe', 'link', int(toe), b))
    tgt = S['apron' + s].ravel() if f else np.r_[S['roof' + s].ravel()]
    b, db = nearest(np.array([cx, 0.83 if f else 1.02, so * 0.58]), tgt); springs.append((f'{w} strut', 'strut', int(lo), b)); J['strut ' + w] = round(float(np.linalg.norm(P[b - 1] - P[lo - 1])), 3)
# a skin island without a joint would fly off: tie it down
F_all = SF; comp = trimesh.graph.connected_components(trimesh.Trimesh(SV, SF, process=False).edges_unique, nodes=np.unique(SF)); isl = 0
allstruct = np.unique(np.concatenate([np.asarray(v).ravel() for k, v in S.items()]))
clip_nodes = {a for _, _, a, _ in springs}; paired = {n for p_ in pairs for n in p_}
for c in comp:
    ids = sid[np.asarray(c)]
    if sum(int(i) in paired or int(i) in clip_nodes for i in ids) >= 3: continue
    others = np.setdiff1d(np.r_[allstruct, sid[used_skin]], ids); others = np.array([o for o in others if o not in clip_nodes]); t = cKDTree(P[others - 1]); d, k = t.query(P[ids - 1]); done = []
    for i in np.argsort(d):
        if len(done) >= 4: break
        if all(np.linalg.norm(P[ids[i] - 1] - y) > 0.05 for y in done): pairs.append((int(ids[i]), int(others[k[i]]))); done.append(P[ids[i] - 1])
    isl += 1
J['islands tied'] = isl
print({k: v for k, v in J.items()})
zero = [k for k, v in J.items() if v == 0 and k != 'islands tied']; print('MISSING JOINTS', zero)
# clusters of welded nodes -> rigid bodies
par = {}
def find(a):
    par.setdefault(a, a)
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
for a, b in pairs: par[find(a)] = find(b)
for w, h in hubs.items():
    for n in h['rigid'][1:]: par[find(int(n))] = find(int(h['rigid'][0]))
cl = {}
for a in list(par): cl.setdefault(find(a), []).append(a)
clusters = [sorted(c) for c in cl.values() if len(c) > 1]
print('rigid clusters', len(clusters), 'largest', sorted(map(len, clusters))[-6:])
hubroot = {w: find(int(h['rigid'][0])) for w, h in hubs.items()}

# ------------------------------------------------ impactor
imp = None; IMPACTORS = ('hammer', 'barrier'); xw = float(P[:, 0].max() + 0.003); zp = {'post': 0.0, 'post_l': -0.45}.get(case)
if case in ('post', 'post_l'):   # round steel post, 48 cm across
    m = np.abs(P[:, 2] - zp) < 0.238; xw = float((P[m, 0] - 0.24 + np.sqrt(0.24 ** 2 - (P[m, 2] - zp) ** 2)).max() + 0.003)
    th = np.arange(48) * 2 * np.pi / 48; ys = np.linspace(GROUND + 0.004, 1.90, 53)
    D = np.array([add(np.stack([xw + 0.24 - 0.24 * np.cos(th), np.full(48, y), zp + 0.24 * np.sin(th)], 1)) for y in ys]); pi = part('barrier', 'rigid'); pi['quad'] = quads(np.hstack([D, D[:, :1]])); pi['nodes'] = imp = D.ravel()
if case == 'offset':             # block over the driver's 40 %: 1.1 m high, its inner edge at z = -0.11
    xw = float(P[P[:, 2] < -0.11, 0].max() + 0.003); r = 0.05; a = np.linspace(0, np.pi / 2, 5)
    prof = [(xw, z) for z in np.linspace(-1.50, -0.11 - r, 40)] + [(xw + r - r * np.cos(q), -0.11 - r + r * np.sin(q)) for q in a[1:]] + [(x, -0.11) for x in np.linspace(xw + r, xw + 1.3, 36)[1:]]
    ys = np.linspace(GROUND + 0.004, GROUND + 1.10, 32); D = np.array([add([(x, y, z) for x, z in prof]) for y in ys]); pi = part('barrier', 'rigid'); pi['quad'] = quads(D)
    E = np.array([add([(x, GROUND + 1.10, z) for z in np.linspace(-1.50, -0.115, 40)]) for x in np.linspace(xw + 0.004, xw + 1.3, 37)]); pi['quad'] += quads(E); imp = np.r_[D.ravel(), E.ravel()]; pi['nodes'] = imp
if case == 'side':
    r, zc = 0.80, SV[(np.abs(SV[:, 0] + 0.1) < 0.7), 2].min() - 0.02
    if True:
        cx, cy = -0.10, 0.11 + 0.88
        th = np.arange(72) * 2 * np.pi / 72; rows = []
        prof = [(0.80, -0.20), (0.80, -0.10), (0.795, -0.03), (0.775, -0.008), (0.75, 0.0)] + [(q, 0.0) for q in np.linspace(0.70, 0.05, 15)]
        D = np.array([add(np.stack([cx + q * np.cos(th), cy + q * np.sin(th), np.full(72, zc + dz)], 1)) for q, dz in prof]); pi = part('hammer', 'rigid'); pi['quad'] = quads(np.hstack([D, D[:, :1]])); pi['nodes'] = D.ravel()
        imp = D.ravel()
P = np.array(nodes)

# ------------------------------------------------ write
MAT = {  # rho, E, nu, a, b, n, eps_max
 'mild': (7850, 2.1e11, .3, 2.0e8, 4.2e8, .40, .55), 'hsla': (7850, 2.1e11, .3, 4.2e8, 5.0e8, .25, .40), 'steel': (7850, 2.1e11, .3, 2.8e8, 4.6e8, .35, .45), 'uhss': (7850, 2.1e11, .3, 9.0e8, 5.0e8, .20, .16),
 'frp': (1600, 9.0e9, .3, 8.5e7, 7.0e7, .60, .035), 'laminated': (2500, 3.0e10, .22, 4.0e7, 6.0e6, .5, .30), 'tempered': (2500, 7.0e10, .22, 1.0e8, 1.0e7, 1.0, .010),
 'alu': (2700, 7.0e10, .33, 2.0e8, 2.6e8, .35, .14), 'crmo': (7850, 2.1e11, .3, 4.8e8, 4.0e8, .20, .25), 'block': (7850, 2.1e11, .3, 1.6e8, 3.0e8, .4, 0)}
PROP = {'sheet': ('mild', .0008), 'frp': ('frp', .003), 'laminated': ('laminated', .005), 'tempered': ('tempered', .004), 'rail': ('hsla', .0022), 'crashbox': ('hsla', .0016), 'sill': ('hsla', .0016), 'railm': ('hsla', .0022), 'pillar': ('hsla', .0016),
 'apron': ('steel', .0014), 'uhss': ('uhss', .0020), 'cage': ('crmo', .0025), 'beam': ('uhss', .0020), 'thin': ('steel', .0012), 'thin2': ('steel', .0018), 'heavy': ('mild', .0022), 'engine': ('block', .006), 'rim': ('alu', .007), 'spokes': ('alu', .009), 'tyre': ('rubber', .010), 'rigid': ('block', .010)}
def area(pr):
    a = 0.0
    if pr['tri']: t = P[np.array(pr['tri']) - 1]; a += 0.5 * np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1).sum()
    if pr['quad']: q = P[np.array(pr['quad']) - 1]; a += 0.5 * np.linalg.norm(np.cross(q[:, 2] - q[:, 0], q[:, 3] - q[:, 1]), axis=1).sum()
    return a
AR = {k: area(p) for k, p in parts.items()}
rho = {p['prop']: (1250.0 if PROP[p['prop']][0] == 'rubber' else MAT[PROP[p['prop']][0]][0]) for p in parts.values()}
mass = lambda: {k: AR[k] * PROP[p['prop']][1] * rho[p['prop']] for k, p in parts.items()}
rho['engine'] *= 190.0 / mass()['engine']
tot = sum(v for k, v in mass().items() if k not in IMPACTORS); add_ = 1470.0 + 75.0 - tot; base = {q: sum(v for k, v in mass().items() if parts[k]['prop'] == q) for q in ('heavy', 'railm', 'sill')}
for q, share in (('heavy', 0.45), ('railm', 0.35), ('sill', 0.20)): rho[q] *= 1 + add_ * share / base[q]      # drivetrain, interior, fuel and driver ride on the platform
heavy = add_
M = mass(); print('mass', round(sum(v for k, v in M.items() if k not in IMPACTORS)), 'structure+skin', round(tot - heavy), 'wheel', round(sum(v for k, v in M.items() if k.endswith('_FL')), 1), 'floor density x', round(rho['heavy'] / 7850, 1))
f = open(out + '_0000.rad', 'w'); w = f.write
w(f'#RADIOSS STARTER\n/BEGIN\nZ350\n      2026         0\n                  kg                   m                   s\n                  kg                   m                   s\n/TITLE\n350Z {case} {V0} m/s\n')
w('/DEF_SHELL\n#   ISHELL    ISMSTR    ITHICK     IPLAS   ISTRAIN                        I_SH3N     IDRIL\n        24         0         1         1         1                             0         0\n')
pk = list(PROP)
for i, k in enumerate(pk, 1):
    mn, t = PROP[k]
    if k not in rho: continue
    if mn == 'rubber': w(f'/MAT/ELAST/{i}\ntyre carcass\n#              RHO_I\n{rho[k]:20g}\n#                  E                  Nu\n{1.2e8:20g}{0.40:20g}\n')
    else:
        _, E_, nu, a, b, n, ep = MAT[mn]
        w(f'/MAT/PLAS_JOHNS/{i}\n{k}\n#              RHO_I\n{rho[k]:20g}\n#                  E                  Nu     Iflag\n{E_:20g}{nu:20g}         0\n#                  a                   b                   n           EPS_p_max            SIG_max0\n{a:20g}{b:20g}{n:20g}{ep:20g}{0:20g}\n')
        w('#                  c           EPS_DOT_0       ICC   Fsmooth               F_cut               Chard\n                   0                   0         0         0                   0                   0\n#                  m              T_melt              rhoC_p                 T_r\n                   0                   0                   0                   0\n')
    w(f'/PROP/TYPE1/{i}\n{k}\n#   Ishell    Ismstr     Ish3n    Idrill                            P_thick_fail\n         0         0         0         0                                       0\n#                 hm                  hf                  hr                  dm                  dn\n                   0                   0                   0                   0                   0\n#        N   Istrain               Thick              Ashear              Ithick     Iplas\n         5         1{t:20g}                   0                   1         1\n')
FN = {}   # spring curves
FN['clip'] = (11, [(-1, -1.5e3), (-.004, -1.0e3), (-.002, -9e2), (0, 0), (.002, 8.5e2), (.010, 6.5e2), (1, 6.5e2)], 6e5, -0.5, 0.010)   # push clips and rivets, about 0.85 kN each
FN['link'] = (12, [(-1, -2.4e4), (-.05, -2.2e4), (-.015, -3.0e4), (-.004, -3.8e4), (0, 0), (.004, 4.6e4), (.025, 5.2e4), (1, 5.2e4)], 1.3e7, -0.13, 0.028)   # arms: bend in compression, ball joints pull out
FN['strut'] = (13, [(-1, -9e4), (-.16, -8.5e4), (-.12, -7.0e4), (-.095, -1.5e4), (-.08, -5.5e3), (0, 0), (.05, 3.5e3), (.08, 4.0e4), (1, 4e4)], 1.2e6, -0.6, 0.12)
for k, (fid, pts, K, dmin, dmax) in FN.items():
    w(f'/FUNCT/{fid}\n{k}\n#                  X                   Y\n' + ''.join(f'{x:20g}{y:20g}\n' for x, y in pts))
    w(f'/PROP/TYPE4/{50 + fid}\n{k}\n#                  M                               sensor_ID    Isflag     Ileng\n{0.05 if k == "clip" else 1.0:20g}                                       0         0         0\n#                  K                   C                   A                   B                   D\n{K:20g}{(5 if k == "clip" else (2.0e3 if k == "strut" else 200)):20g}                   1                   0                   0\n')
    w(f'#funct_ID1         H funct_ID2 funct_ID3 funct_ID4                     delta_min           delta_max\n{fid:10d}         1         0         0         0          {dmin:20g}{dmax:20g}\n#            Fscale1                   E             Ascalex             HSCALE4\n                   0                   0                   0                   0\n')
masters = [add([P[np.array(c) - 1].mean(0)])[0] for c in clusters]
extra = {}
if imp is not None: extra['imp'] = add([P[imp - 1].mean(0)])[0]
if case == 'press': extra['platen'] = add([(0.0, SV[:, 1].max() + 0.004, 0.0)])[0]
w('/NODE\n' + ''.join(f'{i:10d}{p[0]:20.7f}{p[1]:20.7f}{p[2]:20.7f}\n' for i, p in enumerate(nodes, 1)))
eid = 1
for k, p in parts.items():
    i = pk.index(p['prop']) + 1; pid = p['pid']; w(f'/PART/{pid}\n{k}\n{i:10d}{i:10d}         0\n')
    if p['quad']: w(f'/SHELL/{pid}\n'); 
    for q in p['quad']: w(f'{eid:10d}' + ''.join(f'{int(n):10d}' for n in q) + '\n'); eid += 1
    if p['tri']: w(f'/SH3N/{pid}\n')
    for q in p['tri']: w(f'{eid:10d}' + ''.join(f'{int(n):10d}' for n in q) + '\n'); eid += 1
nshell = eid - 1
for j, k in enumerate(FN):
    w(f'/PART/{200 + j}\n{k}\n{50 + FN[k][0]:10d}         0         0\n/SPRING/{200 + j}\n')
    for nm, pr, a, b in springs:
        if pr == k: w(f'{eid:10d}{a:10d}{b:10d}\n'); eid += 1
def grnod(gid, title, ids):
    ids = [int(i) for i in ids]; w(f'/GRNOD/NODE/{gid}\n{title}\n' + ''.join(''.join(f'{n:10d}' for n in ids[k:k + 10]) + '\n' for k in range(0, len(ids), 10)))
def plist(ids): return ''.join(''.join(f'{n:10d}' for n in ids[k:k + 10]) + '\n' for k in range(0, len(ids), 10))
car = [p['pid'] for k, p in parts.items() if k not in IMPACTORS]; allp = [p['pid'] for p in parts.values()]
w('/GRNOD/PART/1\ncar\n' + plist(car) + '/GRNOD/PART/2\nall\n' + plist(allp) + '/SURF/PART/2\nall\n' + plist(allp))
grnod(3, 'masters', masters); 
def rbody(rid, name, mst, gid, ms=0.0, J_=(0, 0, 0)):
    w(f'/RBODY/{rid}\n{name}\n#  node_ID   sens_ID   Skew_ID    Ispher                Mass   grnd_ID     Ikrem      ICoG   surf_ID\n{mst:10d}         0         0         0{ms:20g}{gid:10d}         0         0         0\n{J_[0]:20g}{J_[1]:20g}{J_[2]:20g}\n                   0                   0                   0\n         0         0\n')
for i, (c, mm) in enumerate(zip(clusters, masters)): grnod(100 + i, f'weld{i}', c); rbody(100 + i, f'weld{i}', mm, 100 + i)
VEL = {'front': (V0, 0, 0), 'offset': (V0, 0, 0), 'post': (V0, 0, 0), 'post_l': (V0, 0, 0), 'tail': (-V0, 0, 0), 'side': (0, 0, 0), 'flank': (0, 0, -V0), 'press': (0, 0, 0), 'drop': (0, -V0, 0)}[case]
if any(VEL):
    for i, g in enumerate((1, 3), 1): w(f'/INIVEL/TRA/{i}\nspeed{i}\n{VEL[0]:20g}{VEL[1]:20g}{VEL[2]:20g}{g:10d}         0\n')
if case in ('offset', 'post', 'post_l'):
    grnod(5, 'barrier', imp); grnod(6, 'barrier master', [extra['imp']]); rbody(9001, 'barrier', extra['imp'], 5, 1000.0, (400, 400, 400)); w('/BCS/1\nbarrier stands\n#  Tra rot   skew_ID  grnod_ID\n   111 111         0         6\n')
if case == 'side':
    grnod(5, 'hammer', imp); grnod(6, 'hammer master', [extra['imp']]); rbody(9001, 'hammer', extra['imp'], 5, 1500.0, (400, 400, 400))
    w(f'/BCS/1\nhammer guide\n#  Tra rot   skew_ID  grnod_ID\n   110 111         0         6\n/INIVEL/TRA/5\nhammer\n{0:20g}{0:20g}{V0:20g}         6         0\n/INIVEL/TRA/6\nhammer shell\n{0:20g}{0:20g}{V0:20g}         5         0\n')
def rwall(i, name, m_, m1, fric, node=0):
    w(f'/RWALL/PLANE/{i}\n{name}\n#  node_ID     Slide grnod_ID1 grnod_ID2\n{node:10d}         2         1         0\n#           D_search                fric            Diameter                ffac       ifq\n{5.0:20g}{fric:20g}{0:20g}{0:20g}         0\n')
    w(f'{0 if node else m_[0]:20g}{0 if node else m_[1]:20g}{0 if node else m_[2]:20g}{0 if node else "":>20}\n{m1[0]:20g}{m1[1]:20g}{m1[2]:20g}\n')
xt = float(P[:, 0].min() - 0.003)
low = GROUND - (4 if case == 'flank' else 0); rwall(1, 'ground', (0, low, 0), (0, low + 1, 0), 0.7)
if case == 'front': rwall(2, 'barrier', (xw, 0.5, 0), (xw - 1, 0.5, 0), 0.40)
if case == 'tail': rwall(2, 'barrier', (xt, 0.5, 0), (xt + 1, 0.5, 0), 0.40)
if case == 'flank': zl = float(P[:, 2].min() - 0.003); rwall(2, 'road', (0, 0.5, zl), (0, 0.5, zl + 1), 0.45)   # the car comes down on its left side
if case == 'press':
    y0 = nodes[extra['platen'] - 1][1]; rwall(2, 'platen', None, (0, y0 - 1, 0), 0.25, int(extra['platen']))
    grnod(7, 'platen', [extra['platen']]); w('/BCS/2\nplaten guide\n#  Tra rot   skew_ID  grnod_ID\n   101 111         0         7\n/FUNCT/2\nconst\n#                  X                   Y\n                   0                   1\n                  10                   1\n')
    w(f'/IMPVEL/1\nplaten\n#funct_IDT       Dir   skew_ID sensor_ID  grnod_ID  frame_ID     Icoor\n         2         Y         0         0         7         0         0\n#           Ascale_x            Fscale_Y              Tstart               Tstop\n                   0{-V0:20g}                   0                   0\n')
# tyre pressure, 2.3 bar on the inside of the carcass
w('/SURF/PART/9\ntyres\n' + plist(tyre_parts) + '/FUNCT/3\npressure\n#                  X                   Y\n                   0                   1\n                  10                   1\n')
w(f'/PLOAD/1\ntyre pressure\n#  surf_ID   fct_IDT   sens_ID\n         9         3         0                             0{2.3e5:20g}\n')
w('/INTER/TYPE7/1\nself contact\n#  Slav_id   Mast_id      Istf      Ithe      Igap                Ibag      Idel     Icurv      Iadm\n         2         2         4         0         3                   0         2         0         0\n#          Fscalegap             Gap_max             Fpenmax\n                   0                   0                   0\n')
w(f'#              Stmin               Stmax          %mesh_size               dtmin  Irem_gap   Irem_i2\n                   0                   0                   0                   0         0         0\n#              Stfac                Fric              Gapmin              Tstart               Tstop\n{1.0:20g}{0.2:20g}{0.0012:20g}{0:20g}{0:20g}\n')
w('#      IBC                        Inacti                VisS                VisF              Bumult\n       000                             1                   0                   0                   0\n#    Ifric    Ifiltr               Xfreq     Iform   sens_ID   fct_IDf             AscaleF   fric_ID\n         0         0                   0         0         0         0                   0         0\n')
w('/TH/RWALL/1\nwall\n#     var1      var2\nDEF\n#     Obj1\n         1\n/END\n'); f.close()
DT = {'front': 2.2e-6, 'offset': 2.2e-6, 'post': 2.2e-6, 'post_l': 2.2e-6, 'tail': 2.4e-6, 'side': 2.4e-6, 'flank': 2.4e-6, 'press': 2.5e-6, 'drop': 2.5e-6}[case]
open(out + '_0001.rad', 'w').write(f'/RUN/Z350/1\n{TEND:20g}\n/ANIM/DT\n{0:20g}{TEND / 24:20g}\n/ANIM/ELEM/EPSP\n/ANIM/VECT/DISP\n/TFILE/0\n{0.0005:20g}\n/PRINT/-200\n/DT/NODA/CST/0\n0.67 {DT:g}\n/END\n')
json.dump(dict(case=case, V0=V0, nodes=len(P), xw=xw, xt=xt, ground=GROUND, zl=float(P[:, 2].min() - 0.003), extra={k: int(v) for k, v in extra.items()}, cab=int(len(P) + 1),
    parts={k: dict(pid=p['pid'], prop=p['prop'], nodes=[int(i) for i in np.unique(p['nodes'])]) for k, p in parts.items()},
    springs=[dict(name=n, prop=pr, a=a, b=b, dmax=FN[pr][4]) for n, pr, a, b in springs], hubs={w_: [int(i) for i in h['rigid']] for w_, h in hubs.items()},
    faces={k: [list(map(int, q)) for q in p['tri'] + p['quad']] for k, p in parts.items()}), open(out + '_meta.json', 'w'))
print('elements', nshell, 'nodes', len(nodes))
