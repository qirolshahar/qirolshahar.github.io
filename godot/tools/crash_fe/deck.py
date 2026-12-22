# Radioss/OpenCourant input deck for a 64 km/h full-width rigid-barrier crash of the 350Z.
# Units: kg, m, s (stress in Pa). Car drives along +X into a wall just ahead of the nose.
import numpy as np, trimesh, sys, json
from scipy.spatial import cKDTree

skin = trimesh.load(sys.argv[1], process=False)
# drop slivers: triangles whose smallest altitude is tiny relative to their longest edge
t = skin.triangles
e = np.linalg.norm(t[:, [1, 2, 0]] - t, axis=2)
area = skin.area_faces
qual = 2 * area / np.maximum(e.max(1), 1e-9) / np.maximum(e.max(1), 1e-9)
keep = qual > 0.08
skin = trimesh.Trimesh(skin.vertices, skin.faces[keep], process=False); skin.remove_unreferenced_vertices()
print('slivers dropped', int((~keep).sum()))
out = sys.argv[2]
V0 = 64 / 3.6
TEND = float(sys.argv[3]) if len(sys.argv) > 3 else 0.12

nodes = []          # (x,y,z)
def add_nodes(P):
    i0 = len(nodes) + 1
    nodes.extend([tuple(p) for p in P])
    return np.arange(i0, i0 + len(P))

parts = {}          # pid -> dict(name, kind 'tri'/'quad', elems list, prop, mat)
def part(pid, name, prop, mat):
    parts[pid] = dict(name=name, tri=[], quad=[], prop=prop, mat=mat)
    return parts[pid]

# ---------------- skin (0.8 mm mild steel) ----------------
sk = part(1, 'skin', 1, 1)
skin_ids = add_nodes(skin.vertices)
sk['tri'] = [tuple(skin_ids[f]) for f in skin.faces]

def grid_quads(ids):  # ids: (nu, nv) array, quads between
    q = []
    for i in range(ids.shape[0] - 1):
        for j in range(ids.shape[1] - 1):
            q.append((ids[i, j], ids[i + 1, j], ids[i + 1, j + 1], ids[i, j + 1]))
    return q

def tube(p0, u, v, w, L, a, b, h, amp=0.0, lam=0.1, closed=True):
    """Rectangular tube along u (length L), section a (along v) x b (along w)."""
    p0, u, v, w = map(np.asarray, (p0, u, v, w))
    na, nb = max(2, int(round(a / h))), max(2, int(round(b / h)))
    # perimeter points, counter-clockwise, with outward normal per point
    per, nrm = [], []
    for k in range(na): per.append((-a / 2 + a * k / na, -b / 2)); nrm.append((0, -1))
    for k in range(nb): per.append((a / 2, -b / 2 + b * k / nb)); nrm.append((1, 0))
    for k in range(na): per.append((a / 2 - a * k / na, b / 2)); nrm.append((0, 1))
    for k in range(nb): per.append((-a / 2, b / 2 - b * k / nb)); nrm.append((-1, 0))
    per, nrm = np.array(per), np.array(nrm, float)
    nl = max(2, int(round(L / h))) + 1
    P = []
    for i in range(nl):
        s = L * i / (nl - 1)
        for (pv, pw), (nv, nw) in zip(per, nrm):
            # square-tube folding trigger: adjacent faces bulge in opposite directions
            face_sign = 1.0 if abs(nv) > 0 else -1.0
            env = np.sin(np.pi * min(1.0, abs(pv) / (a / 2) if abs(nv) == 0 else abs(pw) / (b / 2)) * 0.5 + np.pi / 2) if False else 1.0
            dn = amp * face_sign * np.cos(2 * np.pi * s / lam)
            P.append(p0 + u * s + v * (pv + nv * dn) + w * (pw + nw * dn))
    ids = add_nodes(np.array(P)).reshape(nl, len(per))
    ids = np.hstack([ids, ids[:, :1]])
    return ids, grid_quads(ids)

def plate(p0, u, v, Lu, Lv, h):
    p0, u, v = map(np.asarray, (p0, u, v))
    nu, nv = max(1, int(round(Lu / h))) + 1, max(1, int(round(Lv / h))) + 1
    P = [p0 + u * Lu * i / (nu - 1) + v * Lv * j / (nv - 1) for i in range(nu) for j in range(nv)]
    ids = add_nodes(np.array(P)).reshape(nu, nv)
    return ids, grid_quads(ids)

X, Y, Z = np.eye(3)
H = 0.015
xfw = 0.80                                    # firewall / dash
# bumper beam just behind the bumper cover
sv = skin.vertices
m = (np.abs(sv[:, 2]) < 0.45) & (sv[:, 1] > 0.33) & (sv[:, 1] < 0.50)
x_cover = np.percentile(sv[m, 0], 5) if m.any() else 2.05
xbf = x_cover - 0.035; xbb = xbf - 0.055
print('cover front at y~0.4:', round(x_cover, 3), 'beam', round(xbb, 3), '-', round(xbf, 3))

ry, rz, rw, rh = 0.40, 0.40, 0.10, 0.14
rails, rail_q = [], []
for sz in (-1, 1):
    # main rail: 1.8 mm HSLA from the dash to the crash box
    ids, q = tube((xfw, ry, sz * rz), X, Z, Y, (xbb - 0.20) - xfw, rw, rh, H, amp=0.0006, lam=0.11)
    rails.append(ids); part(2 + (0 if sz < 0 else 10), f'rail{sz}', 2, 2)['quad'] += q
    # crash box: 1.4 mm, the first thing to fold
    ids2, q2 = tube((xbb - 0.20, ry, sz * rz), X, Z, Y, 0.20, rw, rh, H, amp=0.0008, lam=0.07)
    rails.append(ids2); part(3 + (0 if sz < 0 else 10), f'crashbox{sz}', 3, 2)['quad'] += q2
# rail to crash box welded flange
links = []
links.append(np.concatenate([rails[0][-1], rails[1][0]]))
links.append(np.concatenate([rails[2][-1], rails[3][0]]))

# upper rails / strut aprons, above the wheels
ury, urz = 0.86, 0.60
uppers = []
for sz in (-1, 1):
    ids, q = tube((xfw, ury, sz * urz), X, Z, Y, 1.80 - xfw, 0.05, 0.05, H, amp=0.0004, lam=0.09)
    uppers.append(ids); part(4 + (0 if sz < 0 else 10), f'apron{sz}', 4, 3)['quad'] += q

# bumper beam 2.0 mm, box 0.055 deep (x) x 0.12 tall (y), across the car
beam, q = tube((xbb + 0.0275, ry, -0.68), Z, X, Y, 1.36, 0.055, 0.12, H)
part(5, 'beam', 5, 4)['quad'] += q
# radiator support: posts on the rails and a top tie bar
xr = xbb - 0.12
posts = []
for sz in (-1, 1):
    ids, q = tube((xr, ry + rh / 2, sz * rz), Y, X, Z, 0.78 - (ry + rh / 2), 0.035, 0.035, H)
    posts.append(ids); part(6, 'radsupport', 6, 3)['quad'] += q
topbar, q = tube((xr, 0.78, -0.62), Z, X, Y, 1.24, 0.035, 0.035, H)
parts[6]['quad'] += q

# firewall and engine: rigid, part of the body shell behind
fw, q = plate((xfw, 0.20, -0.72), Y, Z, 0.76, 1.44, 0.04)
part(7, 'firewall', 7, 3)['quad'] += q
eng = []
P = np.array(nodes)
N = len(P)
tree_skin = cKDTree(P[skin_ids - 1])

def near_skin(p, r):
    return skin_ids[tree_skin.query_ball_point(p, r)]

# crash box front ends welded to the beam
for sz, k in ((-1, 1), (1, 3)):
    ring = rails[k][-1]
    bm = beam.ravel()
    c = P[ring - 1].mean(0)
    sel = bm[(np.abs(P[bm - 1, 2] - c[2]) < rw / 2 + 0.01) & (np.abs(P[bm - 1, 1] - c[1]) < rh / 2 + 0.01) & (P[bm - 1, 0] < xbb + 0.008)]
    links.append(np.concatenate([ring, sel]))
# radiator posts on the rails
for sz, k in ((-1, 0), (1, 2)):
    bot = posts[(sz + 1) // 2][0]
    rr = rails[k].ravel()
    c = P[bot - 1].mean(0)
    sel = rr[np.linalg.norm(P[rr - 1] - c, axis=1) < 0.05]
    if len(sel) == 0:
        rr = rails[k + 1].ravel(); sel = rr[np.linalg.norm(P[rr - 1] - c, axis=1) < 0.05]
    links.append(np.concatenate([bot, sel]))
    top = posts[(sz + 1) // 2][-1]
    tb = topbar.ravel(); c = P[top - 1].mean(0)
    links.append(np.concatenate([top, tb[np.linalg.norm(P[tb - 1] - c, axis=1) < 0.04]]))
# tie bar ends to the aprons
for sz, k in ((-1, 0), (1, 1)):
    tb = topbar.ravel(); end = tb[np.abs(P[tb - 1, 2] - sz * 0.62) < 0.02]
    links.append(np.concatenate([end, uppers[k][-1]]))
# fenders bolted along the aprons, bumper cover clipped to the beam, bonnet latch
bolts = 0
for k in (0, 1):
    for ring in uppers[k][6::8]:
        c = P[ring - 1].mean(0)
        d, i = tree_skin.query(c)
        if d < 0.12:
            links.append(np.concatenate([ring[:3], near_skin(P[skin_ids[i] - 1], 0.02)])); bolts += 1
for zc in (-0.55, -0.25, 0.25, 0.55):
    bm = beam.ravel()
    j = bm[np.argmin(np.linalg.norm(P[bm - 1] - (xbf, ry, zc), axis=1))]
    d, i = tree_skin.query(P[j - 1])
    if d < 0.09: links.append(np.concatenate([[j], near_skin(P[skin_ids[i] - 1], 0.02)])); bolts += 1
tb = topbar.ravel(); j = tb[np.argmin(np.linalg.norm(P[tb - 1] - (xr, 0.80, 0.0), axis=1))]
d, i = tree_skin.query(P[j - 1])
if d < 0.15: links.append(np.concatenate([[j], near_skin(P[skin_ids[i] - 1], 0.02)])); bolts += 1
print('skin attachments', bolts)

# the body behind the dash is rigid: 1450 kg car in total
cabin = set(skin_ids[P[skin_ids - 1, 0] < 0.90].tolist())
cabin |= set(fw.ravel().tolist())
for e in eng: cabin |= set(e.tolist())
for ids in (rails[0], rails[2], uppers[0], uppers[1]): cabin |= set(ids[0].tolist())
cabin = np.array(sorted(cabin))
links = [np.unique(l) for l in links]
# a node can belong to one rigid body only
used = set(cabin.tolist()); clean = []
for l in links:
    l = np.array([n for n in l if n not in used])
    if len(l) >= 2: clean.append(l); used |= set(l.tolist())
links = clean

# clearance report: structure vs skin
struct_nodes = np.setdiff1d(np.arange(1, N + 1), np.concatenate([skin_ids, fw.ravel()] + eng))
d, _ = tree_skin.query(P[struct_nodes - 1])
print('structure-skin min clearance', round(d.min(), 4), 'nodes', N)

masters = []
def newnode(p):
    nodes.append(tuple(p)); return len(nodes)
cab_master = newnode((0.10, 0.50, 0.0))
ground = newnode((2.10, 0.50, 0.0))
lk_masters = [newnode(P[l - 1].mean(0)) for l in links]
N = len(nodes)

f = open(out + '_0000.rad', 'w')
w = f.write
w('#RADIOSS STARTER\n/BEGIN\nZ350\n      2026         0\n                  kg                   m                   s\n                  kg                   m                   s\n')
w('/TITLE\n350Z full width rigid barrier 64 km/h\n')
w('/DEF_SHELL\n#   ISHELL    ISMSTR    ITHICK     IPLAS   ISTRAIN                        I_SH3N     IDRIL\n        24         0         1         1         1                             0         0\n')
mats = {1: ('mild steel', 2.1e8, 4.2e8, 0.40), 2: ('HSLA rail', 4.2e8, 5.0e8, 0.25), 3: ('steel', 2.6e8, 4.5e8, 0.35), 4: ('beam UHSS', 6.0e8, 4.0e8, 0.20)}
for mid, (nm, a, b, n) in mats.items():
    w(f'/MAT/PLAS_JOHNS/{mid}\n{nm}\n#              RHO_I\n{7850:20g}\n#                  E                  Nu     Iflag\n{2.1e11:20g}{0.3:20g}         0\n')
    w(f'#                  a                   b                   n           EPS_p_max            SIG_max0\n{a:20g}{b:20g}{n:20g}{0:20g}{0:20g}\n')
    w('#                  c           EPS_DOT_0       ICC   Fsmooth               F_cut               Chard\n                   0                   0         0         0                   0                   0\n')
    w('#                  m              T_melt              rhoC_p                 T_r\n                   0                   0                   0                   0\n')
props = {1: 0.0008, 2: 0.0022, 3: 0.0016, 4: 0.0014, 5: 0.0022, 6: 0.0012, 7: 0.0020}
for pid, t in props.items():
    w(f'/PROP/TYPE1/{pid}\nshell {t*1000:.1f} mm\n#   Ishell    Ismstr     Ish3n    Idrill                            P_thick_fail\n         0         0         0         0                                       0\n')
    w('#                 hm                  hf                  hr                  dm                  dn\n                   0                   0                   0                   0                   0\n')
    w(f'#        N   Istrain               Thick              Ashear              Ithick     Iplas\n         5         1{t:20g}                   0                   1         1\n')
w('/NODE\n')
for i, p in enumerate(nodes, 1): w(f'{i:10d}{p[0]:20.7f}{p[1]:20.7f}{p[2]:20.7f}\n')
eid = 1
for pid, pr in sorted(parts.items()):
    w(f'/PART/{pid}\n{pr["name"]}\n{pr["prop"]:10d}{pr["mat"]:10d}         0\n')
    if pr['quad']:
        w(f'/SHELL/{pid}\n')
        for q in pr['quad']: w(f'{eid:10d}' + ''.join(f'{int(n):10d}' for n in q) + '\n'); eid += 1
    if pr['tri']:
        w(f'/SH3N/{pid}\n')
        for q in pr['tri']: w(f'{eid:10d}' + ''.join(f'{int(n):10d}' for n in q) + '\n'); eid += 1
print('elements', eid - 1)

def grnod(gid, title, ids):
    w(f'/GRNOD/NODE/{gid}\n{title}\n')
    ids = list(ids)
    for k in range(0, len(ids), 10): w(''.join(f'{int(n):10d}' for n in ids[k:k + 10]) + '\n')

allparts = sorted(parts)
w('/GRNOD/PART/1\nall\n' + ''.join(f'{p:10d}' for p in allparts) + '\n')
w('/GRNOD/PART/5\ndeformable\n' + ''.join(f'{p:10d}' for p in allparts if p not in (7, 8)) + '\n')
w('/SURF/PART/2\nall\n' + ''.join(f'{p:10d}' for p in allparts) + '\n')
grnod(3, 'cabin', cabin)
grnod(4, 'cabin master', [cab_master])
w('/RBODY/1\ncabin\n#  node_ID   sens_ID   Skew_ID    Ispher                Mass   grnd_ID     Ikrem      ICoG   surf_ID\n')
w(f'{cab_master:10d}         0         0         0{1350.0:20g}         3         0         1         0\n')
w(f'{250.0:20g}{900.0:20g}{900.0:20g}\n                   0                   0                   0\n         0         0\n')
for k, (l, mn) in enumerate(zip(links, lk_masters)):
    grnod(100 + k, f'weld{k}', l)
    w(f'/RBODY/{10 + k}\nweld{k}\n{mn:10d}         0         0         0                   0{100 + k:10d}         0         0         0\n')
    w('                   0                   0                   0\n                   0                   0                   0\n         0         0\n')
w('/BCS/1\ncabin straight\n#  Tra rot   skew_ID  grnod_ID\n   011 111         0         4\n')
grnod(6, 'ground', [ground])
# suspension and tyres carry the front axle: the rails cannot rise or dive there
allr = np.unique(np.concatenate([r.ravel() for r in rails]))
axle = [n for n in allr if 1.18 < P[n - 1, 0] < 1.38 and n not in used]
grnod(7, 'axle', axle)
w('/BCS/3\naxle\n#  Tra rot   skew_ID  grnod_ID\n   010 000         0         7\n')
print('axle nodes', len(axle))
w('/BCS/2\nground\n#  Tra rot   skew_ID  grnod_ID\n   111 111         0         6\n')
# engine stack-up, mounts and firewall: nothing until the engine bay is used up, then a crush plateau
w('/FUNCT/1\nengine bay crush\n#                  X                   Y\n')
for x, y in ((-2.0, -5.4e5), (-0.62, -5.0e5), (-0.52, -4.4e5), (-0.47, -1.0e5), (-0.45, 0.0), (0.0, 0.0), (1.0, 0.0)):
    w(f'{x:20g}{y:20g}\n')
w('/PROP/TYPE4/9\nengine bay\n#                  M                               sensor_ID    Isflag     Ileng\n                 0.1                                       0         0         0\n')
w('#                  K                   C                   A                   B                   D\n               5.0E7                   0                   1                   0                   0\n')
w('#funct_ID1         H funct_ID2 funct_ID3 funct_ID4                     delta_min           delta_max\n         1         1         0         0         0                             0                   0\n')
w('#            Fscale1                   E             Ascalex             HSCALE4\n                   0                   0                   0                   0\n')
w('/PART/9\nengine bay\n         9         0         0\n/SPRING/9\n')
w(f'{eid:10d}{cab_master:10d}{ground:10d}\n')
w(f'/INIVEL/TRA/1\nspeed\n{V0:20g}{0:20g}{0:20g}         1         0\n')
w(f'/INIVEL/TRA/2\nspeed body\n{V0:20g}{0:20g}{0:20g}         4         0\n')
xw = P[:, 0].max() + 0.003
w(f'/RWALL/PLANE/1\nbarrier\n#  node_ID     Slide grnod_ID1 grnod_ID2\n         0         2         1         0\n')
w(f'#           D_search                fric            Diameter                ffac       ifq\n{3.0:20g}{0.45:20g}{0:20g}{0:20g}         0\n')
w(f'#                 XM                  YM                  ZM\n{xw:20g}{0:20g}{0:20g}\n#               X_M1                Y_M1                Z_M1\n{xw - 1:20g}{0:20g}{0:20g}\n')
w('/INTER/TYPE7/1\nself contact\n#  Slav_id   Mast_id      Istf      Ithe      Igap                Ibag      Idel     Icurv      Iadm\n         5         2         4         0         1                   0         0         0         0\n')
w('#          Fscalegap             Gap_max             Fpenmax\n                   0                   0                   0\n')
w(f'#              Stmin               Stmax          %mesh_size               dtmin  Irem_gap   Irem_i2\n                   0                   0                   0                   0         0         0\n')
w(f'#              Stfac                Fric              Gapmin              Tstart               Tstop\n{1.0:20g}{0.2:20g}{0.0012:20g}{0:20g}{0:20g}\n')
w('#      IBC                        Inacti                VisS                VisF              Bumult\n       000                             1                   0                   0                   0\n')
w('#    Ifric    Ifiltr               Xfreq     Iform   sens_ID   fct_IDf             AscaleF   fric_ID\n         0         0                   0         0         0         0                   0         0\n')
w('/TH/RWALL/1\nwall\n#     var1      var2\nDEF\n#     Obj1\n         1\n')
w('/END\n'); f.close()

with open(out + '_0001.rad', 'w') as f:
    f.write(f'/RUN/{out.split("/")[-1]}/1\n{TEND:20g}\n/ANIM/DT\n{0:20g}{0.004:20g}\n/ANIM/ELEM/EPSP\n/ANIM/VECT/DISP\n')
    f.write(f'/TFILE/0\n{0.0002:20g}\n/PRINT/-1000\n/DT/NODA/CST/0\n0.67 1.2e-6\n/END\n')
json.dump(dict(skin=[int(skin_ids[0]), int(skin_ids[-1])], nodes=N, xw=xw, cab=int(cab_master), ground=int(ground)), open(out + '_meta.json', 'w'))
print('deck written', out, 'nodes', N, 'rigid links', len(links), 'cabin nodes', len(cabin))
