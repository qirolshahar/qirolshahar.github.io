# Shirin v4 (Dec 29): the district at its REAL place.  The real bridge (Google Earth, Diyor's screenshot) runs 14.4 deg
# east of north from the road along the airport's east side, over the M37 and the river, and lands by the high-rises
# under construction; ChatGPT's V14 core sits at its north end (its main street on the bridge's line), its quarters
# repeat east and west along the cleared lens between the river and the canal road, a park runs along the river.
import bpy, bmesh, math, sys, json, random, numpy as np, mathutils
sys.path.insert(0, '/home/user/sc')
import frames as RF
import frames2 as C
from frames2 import bridge_z, BT0, BT1, Z, BW, AX, AY, T_EDGE, v14_to_st, st_to_v14
random.seed(11)
V2 = '/mnt/project-files/qirol-shahar/shirin-massivi/shirin_massivi.blend'
V14 = '/home/user/cg/v14.blend'
OX, OZ, Y0 = 342.8, -6769.3, -66.0
road = json.load(open('/home/user/sc/out/road.json'))
RL = np.array(road['spur']['line']).reshape(-1, 3)
# land heights (the game's 40 m grid)
G, GX0, GZ0, NX, NZ = 40.0, -4320.0, -9020.0, 267, 202
HL = np.fromfile('/home/user/sc/out/land.dat', np.float32).reshape(NZ, NX)
def land_b(e, n):
    """Blender z of the game's land under Blender point (e, n)"""
    x, z = OX + e, OZ - n
    a = (x - GX0) / G; b = (z - GZ0) / G
    i = int(np.clip(math.floor(a), 0, NX - 2)); j = int(np.clip(math.floor(b), 0, NZ - 2)); a -= i; b -= j
    h00, h10, h01, h11 = HL[j, i], HL[j, i + 1], HL[j + 1, i], HL[j + 1, i + 1]
    h = h00 + (h11 - h01) * a + (h01 - h00) * b if b > a else h00 + (h10 - h00) * a + (h11 - h10) * b
    return float(h) - Y0
cw = C.w; cst = C.to_st
def plane_s(sv, sign=1.0):
    p = cw(sv, 0.0); return mathutils.Vector((p[0], p[1], 0.0)), mathutils.Vector((C.NB[0] * sign, C.NB[1] * sign, 0.0))
def plane_t(tv, sign=1.0):
    p = cw(0.0, tv); return mathutils.Vector((p[0], p[1], 0.0)), mathutils.Vector((C.DB[0] * sign, C.DB[1] * sign, 0.0))
def cut(bm, planes, M=None, clear=False):
    """split bm's faces along the planes (world coords; M: the object's matrix), and with clear drop what lies behind"""
    for co, no in planes:
        if M is not None:
            Mi = M.inverted(); co = Mi @ co; no = (M.to_3x3().transposed() @ no).normalized()
        geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-4, plane_co=co, plane_no=no, clear_inner=clear)
bpy.ops.wm.open_mainfile(filepath=V2)
sc = bpy.context.scene
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for c_ in list(bpy.data.collections): bpy.data.collections.remove(c_)
MAT = bpy.data.materials
def mat(nm, col=None, rough=0.8, metal=0.0):
    m = MAT.get(nm)
    if m is None:
        m = MAT.new(nm); m.use_nodes = True
        b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*col, 1)
        b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    return m
BMS = {}
def B(m):
    if isinstance(m, str): m = MAT[m]
    if m.name not in BMS: BMS[m.name] = (bmesh.new(), m)
    return BMS[m.name][0]
def quad(m, pts):
    bm = B(m); bm.faces.new([bm.verts.new(p) for p in pts])
def uvize(bm, k=4.0):
    """planar texture coordinates: from above on flat faces, along the wall on upright ones (about k metres a tile)"""
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        for l in f.loops:
            co = l.vert.co
            if abs(n.z) > 0.5: l[uv].uv = (co.x / k, co.y / k)
            elif abs(n.x) > abs(n.y): l[uv].uv = (co.y / k, co.z / k)
            else: l[uv].uv = (co.x / k, co.z / k)
def flush(prefix, coll):
    for nm, (bm, m) in list(BMS.items()):
        bm.normal_update(); uvize(bm)
        me = bpy.data.meshes.new(prefix + nm); bm.to_mesh(me); bm.free(); me.materials.append(m)
        ob = bpy.data.objects.new(prefix + nm, me); coll.objects.link(ob)
    BMS.clear()
def strip(m, pts_lr, z_of=None):
    """quads between consecutive (left, right) pairs (3D points)"""
    bm = B(m)
    prev = None
    for l, r in pts_lr:
        cur = (bm.verts.new(l), bm.verts.new(r))
        if prev: bm.faces.new((prev[0], prev[1], cur[1], cur[0]))
        prev = cur
def box(m, c, hx, hy, z0, z1, ang=0.0):
    bm = B(m); ca, sa = math.cos(ang), math.sin(ang); vs = []
    for z in (z0, z1):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append(bm.verts.new((c[0] + sx * hx * ca - sy * hy * sa, c[1] + sx * hx * sa + sy * hy * ca, z)))
    for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        bm.faces.new([vs[i] for i in q])
def cyl(m, c, r, z0, z1, n=12, r1=None):
    bm = B(m); r1 = r if r1 is None else r1
    a_ = [bm.verts.new((c[0] + r * math.cos(2 * math.pi * k / n), c[1] + r * math.sin(2 * math.pi * k / n), z0)) for k in range(n)]
    b_ = [bm.verts.new((c[0] + r1 * math.cos(2 * math.pi * k / n), c[1] + r1 * math.sin(2 * math.pi * k / n), z1)) for k in range(n)]
    for k in range(n): bm.faces.new((a_[k], a_[(k + 1) % n], b_[(k + 1) % n], b_[k]))
    bm.faces.new(b_)
def tube(m, a, b, r, n=8):
    bm = B(m); a = mathutils.Vector(a); b = mathutils.Vector(b); d = (b - a).normalized()
    u = d.orthogonal().normalized(); v = d.cross(u)
    ra = [bm.verts.new(a + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * r) for k in range(n)]
    rb = [bm.verts.new(b + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * r * 0.85) for k in range(n)]
    for k in range(n): bm.faces.new((ra[k], ra[(k + 1) % n], rb[(k + 1) % n], rb[k]))
conc = mat('beton_och'); white = mat('poʻlat_oq'); steel = mat('metall'); water = mat('suv_qoradaryo'); gravel = mat('shagal')
sand = mat('qum'); quay = mat('qirgoq_beton'); asph = mat('yol6')
red = mat('trotuar_qizil', (0.42, 0.2, 0.15), 0.9)
cols = {}
def coll(nm):
    if nm not in cols:
        c_ = bpy.data.collections.new(nm); sc.collection.children.link(c_); cols[nm] = c_
    return cols[nm]
# ======================================================================= the river (Google's satellite view, east)
E_MAX = 6300.0 - OX
ss = [s for s in np.arange(RF.S_[0], RF.S_[-1], 25.0) if RF.w(s, 0)[0] < E_MAX + 200]
for s0, s1 in zip(ss[:-1], ss[1:]):
    l0, h0, l1, h1 = RF.bank_lo(s0), RF.bank_hi(s0), RF.bank_lo(s1), RF.bank_hi(s1)
    for (a0, b0, a1, b1, m, z) in [(l0 - 22, l0 + 4, l1 - 22, l1 + 4, gravel, -0.24), (h0 - 4, h0 + 6, h1 - 4, h1 + 6, gravel, -0.24),
                                   (l0 - 2, h0 + 2, l1 - 2, h1 + 2, water, -0.16)]:
        p = [RF.w(s0, a0), RF.w(s1, a1), RF.w(s1, b1), RF.w(s0, b0)]
        quad(m, [(q[0], q[1], z) for q in p])
for k in range(60):
    s = random.uniform(ss[0] + 300, ss[-1] - 100)
    l, h = RF.bank_lo(s), RF.bank_hi(s)
    if h - l < 100: continue
    t = random.uniform(l + 25, h - 25); L = random.uniform(40, 170); Wd = random.uniform(7, 24)
    quad(sand, [(*RF.w(s + math.cos(2 * math.pi * j / 12) * L / 2, t + math.sin(2 * math.pi * j / 12) * Wd / 2), -0.1) for j in range(12)])
flush('river_', coll('river'))
# ======================================================================= ChatGPT's V14 at the bridge's north end
with bpy.data.libraries.load(V14, link=False) as (src, dst):
    dst.objects = list(src.objects)
col = coll('chatgpt_v14')
new = [o for o in dst.objects if o]
for o in new: col.objects.link(o)
T = mathutils.Matrix.Translation((C.O[0], C.O[1], Z)) @ mathutils.Matrix.Rotation(C.ANGC, 4, 'Z') @ mathutils.Matrix.Translation((-AX, -AY + T_EDGE, 0))
for o in [o for o in new if o.parent is None]: o.matrix_basis = T @ o.matrix_basis
bpy.context.view_layer.update()
def inside_keep_v14(x, y):
    return (-632 <= x <= 600 and -176 <= y <= 197) or (-178 <= x <= 178 and -236 <= y <= -170)
ST_C = (0.0 + 205.0, 755.0)                   # the domed metro station: on the axis, over the rail
def in_station(s, t, m=0.0): return ((s - ST_C[0]) / (48 + m)) ** 2 + ((t - ST_C[1]) / (24 + m)) ** 2 < 1
DROP = ('ZarafshonRiver', '19 | Dala')
for o in list(new):
    if any(o.name.startswith(d) for d in DROP): bpy.data.objects.remove(o); continue
    if o.type != 'MESH': continue
    p = o.matrix_world.translation; s, t = cst(p.x, p.y); x, y = st_to_v14(s, t)
    if o.data.users > 1 or len(o.data.polygons) < 3000 and o.name.startswith(('Chinor', 'V1')):
        if not inside_keep_v14(x, y) or in_station(s, t, 4): bpy.data.objects.remove(o)
        continue
    bm = bmesh.new(); bm.from_mesh(o.data); M = o.matrix_world
    cut(bm, [plane_s(x_ - AX) for x_ in (-632.0, 600.0, -178.0, 178.0)] + [plane_t(y_ - AY + T_EDGE) for y_ in (-176.0, 197.0, -236.0, -170.0)], M)
    dead = []
    for f in bm.faces:
        c = M @ f.calc_center_median(); s, t = cst(c.x, c.y); x, y = st_to_v14(s, t)
        if not inside_keep_v14(x, y): dead.append(f)
        elif in_station(s, t) and c.z > Z + 0.4 and not o.name.startswith('08 | Rail'): dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(o.data); bm.free()
    if len(o.data.polygons) == 0: bpy.data.objects.remove(o)
# the lagoon: water down to the river's level, a granite quay round it
WATERM = ('Lagoon', 'Water')
for o in [o for o in col.objects if o.type == 'MESH' and o.data.users == 1]:
    idx = [i for i, m in enumerate(o.data.materials) if m and m.name.split('.')[0] in WATERM]
    if not idx: continue
    bm = bmesh.new(); bm.from_mesh(o.data); M = o.matrix_world; Mi = M.inverted()
    wf = [f for f in bm.faces if f.material_index in idx]
    if not wf: bm.free(); continue
    bmesh.ops.split(bm, geom=wf)
    wf = [f for f in bm.faces if f.material_index in idx]
    for v in {v for f in wf for v in f.verts}:
        g = M @ v.co; g.z = Z - 1.6; v.co = Mi @ g
    for f in wf:
        for e in f.edges:
            if len([x for x in e.link_faces if x.material_index in idx]) == 1:
                a, b = M @ e.verts[0].co, M @ e.verts[1].co
                quad(quay, [(a.x, a.y, Z - 1.9), (b.x, b.y, Z - 1.9), (b.x, b.y, Z + 0.15), (a.x, a.y, Z + 0.15)])
    bm.to_mesh(o.data); bm.free()
flush('lagoon_', col)
print('V14 placed')
ASPH = np.load('/home/user/sc/asph.npy')
def ga(x, y):
    i = int((x + 700) / 2); j = int((y + 300) / 2)
    return bool(ASPH[max(0, j - 1):j + 2, max(0, i - 1):i + 2].any()) if 0 <= i < 700 and 0 <= j < 300 else False
# V14's chinor are toy trees (3 to 4 m, leaves from 0.4 m): grown to real street plane trees (8 to 10 m), the lowest
# leaves pruned off so people and cars pass under the crowns
TREE_GROW = 2.4
for me_ in {o.data for o in col.objects if o.type == 'MESH' and o.name.startswith('Chinor')}:
    bm_ = bmesh.new(); bm_.from_mesh(me_)
    li_ = {i for i, m in enumerate(me_.materials) if m and ('Leaf' in m.name or 'Foli' in m.name)}
    low_ = [f for f in bm_.faces if f.material_index in li_ and max(v.co.z for v in f.verts) < 1.6]
    bmesh.ops.delete(bm_, geom=low_, context='FACES'); bm_.to_mesh(me_); bm_.free()
for o in [o for o in col.objects if o.type == 'MESH' and o.name.startswith('Chinor')]:
    o.matrix_world = o.matrix_world @ mathutils.Matrix.Scale(TREE_GROW, 4)
n_cut_ = 0
for o in [o for o in col.objects if o.type == 'MESH' and o.name.startswith('Chinor')]:
    xv, yv = st_to_v14(*cst(o.matrix_world.translation.x, o.matrix_world.translation.y))
    if any(ga(xv + dx, yv + dy) for dx, dy in ((0, 0), (5, 0), (-5, 0), (0, 5), (0, -5), (3.5, 3.5), (-3.5, 3.5), (3.5, -3.5), (-3.5, -3.5))):
        bpy.data.objects.remove(o); n_cut_ += 1
print('chinor grown x%.1f, %d off the carriageways' % (TREE_GROW, n_cut_))
exec(open('/home/user/sc/details5.py').read())
exec(open('/home/user/sc/details6.py').read())
exec(open('/home/user/sc/details8.py').read())
# ======================================================================= quarters: V14's wings repeated along the lens
TILES = {'W': (-616.0, -350.0), 'E': (343.0, 581.0)}
YR = (-176.0, 197.0)
ROW = 373.0
SMALLN_T = ('V1', '13 |', '02.10', '04 | Planting', '03 | Workout', '02 | Court', '01 | Football')
def in_tile(k, x, y): a, b = TILES[k]; return a <= x < b and YR[0] <= y <= YR[1]
tile_mesh = {}; tile_trees = {'W': [], 'E': []}
for k in [('W', 0), ('E', 0), ('W', 1), ('E', 1)]:
    k, small_ = k
    bm_t = bmesh.new(); mats_t = []
    for o in [o for o in col.objects if o.type == 'MESH']:
        if o.name.startswith('lagoon_'): continue
        M = o.matrix_world
        if o.data.users > 1:
            p = M.translation; x, y = st_to_v14(*cst(p.x, p.y))
            if not small_ and in_tile(k, x, y) and o.name.startswith('Chinor'): tile_trees[k].append(o)
            continue
        if o.name.startswith(SMALLN_T) != bool(small_): continue
        b = bmesh.new(); b.from_mesh(o.data); b.transform(M)
        dead = [f for f in b.faces if not in_tile(k, *st_to_v14(*cst(*f.calc_center_median().xy))) and f.calc_area() < 400]
        bmesh.ops.delete(b, geom=dead, context='FACES')
        a_, b_ = TILES[k]
        cut(b, [plane_s(a_ - AX, 1.0), plane_s(b_ - AX, -1.0), plane_t(YR[0] - AY + T_EDGE, 1.0), plane_t(YR[1] - AY + T_EDGE, -1.0)], None, True)
        if not b.faces: b.free(); continue
        remap = []
        for m in o.data.materials:
            if m not in mats_t: mats_t.append(m)
            remap.append(mats_t.index(m))
        for f in b.faces: f.material_index = remap[f.material_index] if f.material_index < len(remap) else 0
        tmp = bpy.data.meshes.new('tmp'); b.to_mesh(tmp); b.free(); bm_t.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    me = bpy.data.meshes.new(('tsm_' if small_ else 'tile_') + k); bm_t.to_mesh(me); bm_t.free()
    for m in mats_t: me.materials.append(m)
    tile_mesh[('tsm_' if small_ else '') + k] = me
    print('tile', k, small_, len(me.polygons), 'trees', len(tile_trees[k]))
tcol = coll('tiles')
NB, DB = C.NB, C.DB
def off(ds, dt): return (ds * NB[0] + dt * DB[0], ds * NB[1] + dt * DB[1])
PLACED = []
def put_tile(k, ds, dt):
    e, n = off(ds, dt)
    ob = bpy.data.objects.new('tile_' + k, tile_mesh[k]); tcol.objects.link(ob)
    ob.matrix_world = mathutils.Matrix.Translation((e, n, 0))
    ob2 = bpy.data.objects.new('tsm_' + k, tile_mesh['tsm_' + k]); tcol.objects.link(ob2)
    ob2.matrix_world = mathutils.Matrix.Translation((e, n, 0))
    for tr in tile_trees[k]:
        if random.random() > 0.6: continue
        c = bpy.data.objects.new(tr.name, tr.data); tcol.objects.link(c)
        c.matrix_world = mathutils.Matrix.Translation((e, n, 0)) @ tr.matrix_world
    a, b = TILES[k]; PLACED.append((a - AX + ds, b - AX + ds, YR[0] - AY + T_EDGE + dt, YR[1] - AY + T_EDGE + dt))
def north_t(s): return 1350.0 - 0.0889 * s
def bank_max(s0, s1): return max(C.bank_t(s) or 0 for s in np.arange(s0, s1 + 1, 25.0))
W0, W1 = TILES['W'][0] - AX, TILES['W'][1] - AX
E0, E1 = TILES['E'][0] - AX, TILES['E'][1] - AX
T0 = YR[0] - AY + T_EDGE
TOWERS = (-150.0, 600.0)                 # behind the core: the skyline instead of a row of quarters
for kk, n_cols, wd, a0 in (('W', 3, W1 - W0, W0), ('E', 4, E1 - E0, E0)):
    for i in range(1, n_cols + 1):
        ds = -wd * i if kk == 'W' else wd * i
        s0, s1 = a0 + ds, a0 + wd + ds
        for r in (0, 1):
            dt = r * ROW
            if i == n_cols and r == 1: continue
            if T0 + dt < bank_max(s0, s1) + 25: continue
            if T0 + dt + ROW > north_t(s0 if kk == 'E' else s1) + 5: continue
            put_tile(kk, ds, dt)
s_cur, j = W0, 0
while s_cur < E1 - 20:
    kk = 'WE'[j % 2]; a, b = (W0, W1) if kk == 'W' else (E0, E1)
    if not (s_cur + (b - a) > TOWERS[0] and s_cur < TOWERS[1]): put_tile(kk, s_cur - a, ROW)
    s_cur += (b - a); j += 1
print('tiles placed', len(PLACED), [(round(a),round(b),round(c),round(d)) for a,b,c,d in PLACED])
exec(open('/home/user/sc/details7.py').read())
# plinth walls: the district stands on its flood-safe platform (Z above the plain), a wall round each block
pc = coll('plinth')
for (s0, s1, t0, t1) in PLACED:
    for (sa, ta, sb, tb) in ((s0, t0, s1, t0), (s1, t0, s1, t1), (s1, t1, s0, t1), (s0, t1, s0, t0)):
        a, b = cw(sa, ta), cw(sb, tb)
        quad(quay, [(a[0], a[1], land_b(*a) - 0.4), (b[0], b[1], land_b(*b) - 0.4), (b[0], b[1], Z - 0.03), (a[0], a[1], Z - 0.03)])
# the riverside park: from the quay on the river to the quarters, the whole length of the lens
S_PARK = (min(p[0] for p in PLACED), max(p[1] for p in PLACED))
lawn = mat('Lawn'); paving = mat('Paving')
PARK_T1 = T0 + 2.0
park_rows = []
for s in np.arange(S_PARK[0], S_PARK[1] + 0.1, 10.0):
    tq = (C.bank_t(s) or 250.0) + 24.0
    park_rows.append((s, tq))
# ---- the lake of Shirin's renders: open water between the quarters and the river's dike, an island of gardens in it
LAKE_S = (-520.0, 880.0)
ISL_S = (90.0, 770.0); ISL_C = 430.0
LAKE_Z = Z - 1.6
def lake_span(s):
    """(t at the dike, t at the quarters' shore) of the lake at s, or None"""
    if not (LAKE_S[0] <= s <= LAKE_S[1]): return None
    lo = (C.bank_t(s) or 250.0) + 24.0 + 14.0 + 4.0 * math.sin(s / 61.0)
    hi = T0 - 38.0 - 10.0 * math.sin(s / 83.0 + 1.3) ** 2
    if hi > 400.0: hi -= (hi - 400.0) * math.exp(-(s / 105.0) ** 2)      # the bridge lands on dry ground
    e = min(s - LAKE_S[0], LAKE_S[1] - s) / 90.0
    if e < 1.0:
        mid = (lo + hi) / 2; hw = (hi - lo) / 2 * math.sqrt(max(e, 0.0))
        lo, hi = mid - hw, mid + hw
    return (lo, hi) if hi > lo else (lo, lo)
def isl_span(s):
    L = lake_span(s)
    if L is None or not (ISL_S[0] <= s <= ISL_S[1]): return None
    u = (s - ISL_C) / ((ISL_S[1] - ISL_S[0]) / 2)
    prof = math.sqrt(max(0.0, 1.0 - abs(u) ** 3.5))
    mid = (L[0] + L[1]) / 2 + 6.0 * math.sin(s / 97.0)
    hw = (L[1] - L[0]) / 2 * 0.6 * prof
    return (mid - hw, mid + hw)
def in_lake(s, t, m=0.0):
    """on the lake's water (not on its island), m metres of margin"""
    L = lake_span(s)
    if L is None or not (L[0] - m < t < L[1] + m): return False
    I = isl_span(s)
    return not (I and I[0] + m < t < I[1] - m)
def on_island(s, t, m=0.0):
    I = isl_span(s); return bool(I and I[0] + m < t < I[1] - m)
rows5 = [(s, (C.bank_t(s) or 250.0) + 24.0) for s in np.arange(S_PARK[0], S_PARK[1] + 0.1, 5.0)]
lagw = MAT.get('Lagoon') or water; granite = MAT.get('Granite 1') or quay
def lq(m, s0, ta0, tb0, s1, ta1, tb1, z):
    a, b, c_, d = cw(s0, ta0), cw(s1, ta1), cw(s1, tb1), cw(s0, tb0)
    quad(m, [(a[0], a[1], z), (b[0], b[1], z), (c_[0], c_[1], z), (d[0], d[1], z)])
def wall(s0, t0, s1, t1, face=1):
    a, b = cw(s0, t0), cw(s1, t1)
    pts = [(a[0], a[1], LAKE_Z - 0.4), (b[0], b[1], LAKE_Z - 0.4), (b[0], b[1], Z + 0.15), (a[0], a[1], Z + 0.15)]
    quad(granite, pts if face > 0 else pts[::-1])
    a2, b2 = cw(s0, t0 - 0.8 * face), cw(s1, t1 - 0.8 * face)
    quad(granite, [(a[0], a[1], Z + 0.15), (b[0], b[1], Z + 0.15), (b2[0], b2[1], Z + 0.15), (a2[0], a2[1], Z + 0.15)])
for (s0, t0), (s1, t1) in zip(rows5[:-1], rows5[1:]):
    L0, L1 = lake_span(s0), lake_span(s1)
    if L0 is None or L1 is None:
        lq(lawn, s0, t0, PARK_T1, s1, t1, PARK_T1, Z - 0.04); continue
    lq(lawn, s0, t0, L0[0], s1, t1, L1[0], Z - 0.04)                   # the dike: a park strip on the river's quay
    lq(lawn, s0, L0[1], PARK_T1, s1, L1[1], PARK_T1, Z - 0.04)         # the shore under the quarters
    wall(s0, L0[0], s1, L1[0], -1); wall(s0, L0[1], s1, L1[1], 1)
    I0, I1 = isl_span(s0), isl_span(s1)
    if I0 and I1:
        lq(lagw, s0, L0[0], I0[0], s1, L1[0], I1[0], LAKE_Z); lq(lagw, s0, I0[1], L0[1], s1, I1[1], L1[1], LAKE_Z)
        lq(lawn, s0, I0[0], I0[1], s1, I1[0], I1[1], Z - 0.04)
        wall(s0, I0[0], s1, I1[0], 1); wall(s0, I0[1], s1, I1[1], -1)
        # the island's own promenade round its edge
        lq(paving, s0, I0[0] + 0.8, I0[0] + 5.5, s1, I1[0] + 0.8, I1[0] + 5.5, Z - 0.01)
        lq(paving, s0, I0[1] - 5.5, I0[1] - 0.8, s1, I1[1] - 5.5, I1[1] - 0.8, Z - 0.01)
    else:
        lq(lagw, s0, L0[0], L0[1], s1, L1[0], L1[1], LAKE_Z)
    # promenades on both shores of the lake, with a rail
    lq(paving, s0, L0[0] - 6.0, L0[0] - 0.8, s1, L1[0] - 6.0, L1[0] - 0.8, Z - 0.01)
    lq(paving, s0, L0[1] + 0.8, L0[1] + 7.0, s1, L1[1] + 0.8, L1[1] + 7.0, Z - 0.01)
_I = isl_span(ISL_C); ISL_TC = (_I[0] + _I[1]) / 2
# the island's gardens, pools and water slides: V14's own "Orol bog'lari" (gardens made for an island), whole, on it
ISL_OBJ = ('19 | Orol boglari', '02.10 | Pools and decks', '02.10 | Slides', '02.10 | Entry plaza')
with bpy.data.libraries.load(V14, link=False) as (src2, dst2):
    dst2.objects = [n for n in src2.objects if n.startswith(ISL_OBJ)]
icol = coll('orol')
YC_ = -160.0
Mi_ = T @ mathutils.Matrix.Translation((ISL_C + AX, ISL_TC - YC_ + AY - T_EDGE, 0.0)) @ mathutils.Matrix.Diagonal((0.92, 0.8, 1.0, 1.0))
for o in [o for o in dst2.objects if o]:
    icol.objects.link(o); o.name = 'V13 | Orol ' + o.name
    o.matrix_world = Mi_ @ o.matrix_world
print('island gardens', len(dst2.objects), 'at', ISL_C, round(ISL_TC))
# a big wheel and white domes: the island's rides
def wheel(sc_, tc_, R=24.0, N=36):
    org = cw(sc_, tc_); ux, uy = math.cos(C.ANGC), math.sin(C.ANGC)
    zc = Z + R + 4.0
    def P_(a, r, dw=0.0): return (org[0] + ux * r * math.cos(a) - uy * dw, org[1] + uy * r * math.cos(a) + ux * dw, zc + r * math.sin(a))
    for k in range(N):
        a0, a1 = 2 * math.pi * k / N, 2 * math.pi * (k + 1) / N
        for dw in (-1.6, 1.6):
            p0, p1 = P_(a0, R, dw), P_(a1, R, dw); q0, q1 = P_(a0, R - 0.9, dw), P_(a1, R - 0.9, dw)
            quad(orange_, [p0, p1, q1, q0])
        if k % 3 == 0:
            for dw in (-1.6, 1.6): tube(steel, P_(0, 0, dw), P_(a0, R - 0.5, dw), 0.12, 4)
            c0 = P_(a0, R + 1.2, 0.0); box(porc_w, (c0[0], c0[1]), 1.4, 1.1, c0[2] - 2.2, c0[2], C.ANGC)
    for sg in (-1, 1):
        for dw in (-2.4, 2.4):
            f = P_(math.pi / 2 + sg * 2.6, R * 1.12, dw); tube(steel, (f[0], f[1], Z), P_(0, 0, dw), 0.35, 6)
orange_ = MAT.get('Vermilion'); porc_w = MAT.get('Porcelain')
def isl_path(s_, k):
    I = isl_span(s_)
    if not I: return -1e9
    mid = (I[0] + I[1]) / 2; hw = (I[1] - I[0]) / 2
    return mid + hw * (0.45 if k == 0 else -0.45) * math.sin(s_ / (60.0 if k == 0 else 85.0) + k * 1.7)
for k in (0, 1):
    run = []
    for s_ in np.arange(ISL_S[0] + 25, ISL_S[1] - 25, 3.0):
        t_ = isl_path(s_, k); I = isl_span(s_)
        if I is None or I[1] - I[0] < 30: continue
        run.append(((*cw(s_, t_ - 2.2), Z + 0.0), (*cw(s_, t_ + 2.2), Z + 0.0)))
    if len(run) > 1: strip(paving, run)
wheel(ISL_C + 300, ISL_TC + 4)
for k, (ds_, dt_) in enumerate(((-300, -8), (-250, 18), (230, -16))):
    c_ = cw(ISL_C + ds_, ISL_TC + dt_)
    cyl(porc_w, c_, 9.0, Z, Z + 3.0, 20); cyl(MAT.get('Ice') or porc_w, c_, 9.0, Z + 3.0, Z + 8.5, 20, r1=2.0)
print('lake built', LAKE_S, 'island', ISL_S)
for (s0, t0), (s1, t1) in zip(park_rows[:-1], park_rows[1:]):
    a, b = cw(s0, t0), cw(s1, t1)
    # promenade along the quay, the quay wall down to the water, a rail
    a2, b2 = cw(s0, t0 + 9), cw(s1, t1 + 9)
    quad(paving, [(a[0], a[1], Z - 0.01), (b[0], b[1], Z - 0.01), (b2[0], b2[1], Z - 0.01), (a2[0], a2[1], Z - 0.01)])
    quad(quay, [(a[0], a[1], -0.5), (b[0], b[1], -0.5), (b[0], b[1], Z), (a[0], a[1], Z)])
    a3, b3 = cw(s0, t0 + 0.3), cw(s1, t1 + 0.3)
    quad(steel, [(a3[0], a3[1], Z + 1.0), (b3[0], b3[1], Z + 1.0), (b3[0], b3[1], Z + 1.1), (a3[0], a3[1], Z + 1.1)])
for s_end, (s, tq) in ((S_PARK[0], park_rows[0]), (S_PARK[1], park_rows[-1])):
    a, b = cw(s, tq), cw(s, PARK_T1)
    quad(quay, [(a[0], a[1], land_b(*a) - 0.4), (b[0], b[1], land_b(*b) - 0.4), (b[0], b[1], Z), (a[0], a[1], Z)])
# paths winding through the park, every 120 m a cross path from the quay to the quarters
for s in np.arange(S_PARK[0] + 60, S_PARK[1] - 60, 120.0):
    if abs(s) < 30 or lake_span(s) is not None: continue
    tq = (C.bank_t(s) or 250.0) + 33.0
    P = [(s + 14 * math.sin(u * 2.4), tq + (PARK_T1 - tq) * u) for u in np.linspace(0, 1, 16)]
    strip(paving, [((*cw(p[0] - 2.2, p[1]), Z + 0.0), (*cw(p[0] + 2.2, p[1]), Z + 0.0)) for p in P])
# a long winding promenade and a bike path the length of the park, ponds with granite edges, white pavilions
def mid_t(s): return ((C.bank_t(s) or 250.0) + 24.0 + PARK_T1) / 2
lag = MAT.get('Lagoon') or water
PONDS = []
for s in np.arange(S_PARK[0] + 230, S_PARK[1] - 200, 420.0):
    if abs(s - 205) < 260 or abs(s) < 60 or lake_span(s) is not None: continue
    PONDS.append((s, mid_t(s) + 10, 70.0, min(34.0, (PARK_T1 - (C.bank_t(s) or 250.0)) * 0.16)))
def in_pond(s_, t_, m=0.0): return any(((s_ - a) / (A + m)) ** 2 + ((t_ - b) / (Bq + m)) ** 2 < 1 for a, b, A, Bq in PONDS)
for (ps, pt, A, Bq) in PONDS:
    N = 40
    for k in range(N):
        a0, a1 = 2 * math.pi * k / N, 2 * math.pi * (k + 1) / N
        p0, p1 = cw(ps + A * math.cos(a0), pt + Bq * math.sin(a0)), cw(ps + A * math.cos(a1), pt + Bq * math.sin(a1))
        q0, q1 = cw(ps + (A + 3) * math.cos(a0), pt + (Bq + 3) * math.sin(a0)), cw(ps + (A + 3) * math.cos(a1), pt + (Bq + 3) * math.sin(a1))
        cc = cw(ps, pt)
        quad(lag, [(cc[0], cc[1], Z - 0.35), (p0[0], p0[1], Z - 0.35), (p1[0], p1[1], Z - 0.35), (cc[0], cc[1], Z - 0.35)])
        quad(quay, [(p0[0], p0[1], Z - 0.5), (p1[0], p1[1], Z - 0.5), (p1[0], p1[1], Z + 0.1), (p0[0], p0[1], Z + 0.1)])
        quad(quay, [(p0[0], p0[1], Z + 0.1), (p1[0], p1[1], Z + 0.1), (q1[0], q1[1], Z + 0.1), (q0[0], q0[1], Z + 0.1)])
def path_t(s, k): return mid_t(s) + (55 if k == 0 else -45) * math.sin(s / (95.0 if k == 0 else 140.0) + k)
for k, wd in ((0, 3.2), (1, 2.0)):
    ssx = [s for s in np.arange(S_PARK[0] + 5, S_PARK[1] - 5, 4.0)]
    run = []
    for s in ssx:
        t_ = path_t(s, k)
        if in_pond(s, t_, 4) or abs(s) < 20 or in_lake(s, t_, 8) or on_island(s, t_):
            if len(run) > 1: strip(paving, run)
            run = []; continue
        run.append(((*cw(s, t_ - wd), Z + 0.005), (*cw(s, t_ + wd), Z + 0.005)))
    if len(run) > 1: strip(paving, run)
porc_ = MAT.get('Porcelain'); glass_ = MAT.get('Ice')
for s in np.arange(S_PARK[0] + 150, S_PARK[1] - 100, 300.0):
    if abs(s) < 50 or abs(s - 205) < 200: continue
    t_ = path_t(s, 0) + 14
    if in_pond(s, t_, 12) or in_lake(s, t_, 14) or on_island(s, t_): continue
    c_ = cw(s, t_)
    box(porc_, c_, 9.0, 6.0, Z + 3.6, Z + 4.1, C.ANGC)
    box(glass_, c_, 7.5, 4.5, Z, Z + 3.6, C.ANGC)
# trees in the park (V14's own chinor prototypes)
chinor = [o for o in col.objects if o.type == 'MESH' and o.data.users > 1 and o.name.startswith('Chinor')]
PARKTREES = []
for s in np.arange(S_PARK[0] + 8, S_PARK[1] - 8, 6.5):
    tq = (C.bank_t(s) or 250.0) + 24.0
    for t in np.arange(tq + 16, PARK_T1 - 8, 6.5):
        if abs(s) < 22 or random.random() < 0.15: continue
        ss_, tt_ = s + random.uniform(-2.6, 2.6), t + random.uniform(-2.6, 2.6)
        if in_lake(ss_, tt_, 7): continue
        if on_island(ss_, tt_):
            if abs(ss_ - ISL_C) < 42 and -44 < tt_ - ISL_TC < -10 or any(abs(tt_ - isl_path(ss_, k)) < 4 for k in (0, 1)): continue
            PARKTREES.append((ss_, tt_)); continue
        if in_pond(ss_, tt_, 6) or any(abs(tt_ - path_t(ss_, k)) < 6 for k in (0, 1)) or abs(ss_ - 205) < 160 and tt_ > PARK_T1 - 120: continue
        PARKTREES.append((ss_, tt_))
for ss_, tt_ in PARKTREES:
    src_ = random.choice(chinor); e, n = cw(ss_, tt_)
    c = bpy.data.objects.new(src_.name, src_.data); pc.objects.link(c)
    M = src_.matrix_world.copy(); M.translation = mathutils.Vector((e, n, Z))
    c.matrix_world = M @ mathutils.Matrix.Rotation(random.uniform(0, 6.3), 4, 'Z') @ mathutils.Matrix.Scale(random.uniform(0.8, 1.2), 4)
flush('park_', pc)
print('park', len(PARKTREES), 'trees')
exec(open('/home/user/sc/bridge4.py').read())
exec(open('/home/user/sc/skyline4.py').read())
bpy.ops.wm.save_as_mainfile(filepath='/home/user/sc/shirin_v4.blend')
print('SAVED')
