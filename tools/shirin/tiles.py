# exec'd at the end of compose.py: ChatGPT's quarters (V14's west and east wings) repeated along the whole real bank,
# three rows deep in the middle and narrowing to the ends, as the project's plan; and the project's orange X walkway
# with its two ring decks over the water.
import random
random.seed(5)
TILES = {'W': (-616.0, -350.0), 'E': (343.0, 581.0)}
YR = (-176.0, 197.0)
ROW = 373.0
def in_tile(k, x, y): a, b = TILES[k]; return a <= x < b and YR[0] <= y <= YR[1]
SMALLN_T = ('V1', '13 |', '02.10', '04 | Planting', '03 | Workout', '02 | Court', '01 | Football')
tile_mesh = {}; tile_trees = {'W': [], 'E': []}
v14obs = [o for o in col.objects if o.type == 'MESH']
bpy.context.view_layer.update()
for k in TILES:
    bm_t = bmesh.new(); mats_t = []
    for o in v14obs:
        if o.name == 'lagoon_wall': continue
        M = o.matrix_world
        if o.data.users > 1:
            p = M.translation; s_, t_ = to_st(p.x, p.y); x, y = st_to_v14(s_, t_)
            if in_tile(k, x, y) and o.name.startswith('Chinor'): tile_trees[k].append(o)
            continue
        if o.name.startswith(SMALLN_T): continue
        b = bmesh.new(); b.from_mesh(o.data); b.transform(M)
        dead = []
        for f in b.faces:
            c = f.calc_center_median(); s_, t_ = to_st(c.x, c.y); x, y = st_to_v14(s_, t_)
            if not in_tile(k, x, y): dead.append(f)
        bmesh.ops.delete(b, geom=dead, context='FACES')
        if not b.faces: b.free(); continue
        remap = []
        for m in o.data.materials:
            if m not in mats_t: mats_t.append(m)
            remap.append(mats_t.index(m))
        for f in b.faces: f.material_index = remap[f.material_index] if f.material_index < len(remap) else 0
        tmp = bpy.data.meshes.new('tmp'); b.to_mesh(tmp); b.free()
        # (uv: one layer, as V14's)
        bm_t.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    me = bpy.data.meshes.new('tile_' + k); bm_t.to_mesh(me); bm_t.free()
    for m in mats_t: me.materials.append(m)
    tile_mesh[k] = me
    print('tile', k, len(me.polygons), 'trees', len(tile_trees[k]))
tcol = bpy.data.collections.new('tiles'); sc.collection.children.link(tcol)
def put_tile(k, ds, dt, rot=False):
    e, n = (ds * CA - dt * SA, ds * SA + dt * CA)
    ob = bpy.data.objects.new('tile_' + k, tile_mesh[k]); tcol.objects.link(ob)
    ob.matrix_world = mathutils.Matrix.Translation((e, n, 0))
    for tr in tile_trees[k]:
        if random.random() > 0.3: continue
        c = bpy.data.objects.new(tr.name, tr.data); tcol.objects.link(c)
        c.matrix_world = mathutils.Matrix.Translation((e, n, 0)) @ tr.matrix_world
# columns along the bank: west of the core W tiles, east of it E tiles; inland behind the core both, in turn
W0, W1 = TILES['W'][0] - AX, TILES['W'][1] - AX     # tile spans in s at its own place
E0, E1 = TILES['E'][0] - AX, TILES['E'][1] - AX
def row1_dt(s0, s1):
    hi = max(bank_hi(s) for s in np.arange(s0, s1 + 1, 20.0))
    return (hi + 30.0) - T_EDGE
placed = 0
cols = []
k = 1
while True:
    ds = -(W1 - W0) * k
    s0, s1 = W0 + ds, W1 + ds
    if s1 < S0 - 60: break
    cols.append(('W', ds, s0, s1)); k += 1
k = 1
while True:
    ds = (E1 - E0) * k
    s0, s1 = E0 + ds, E1 + ds
    if s0 > S1 + 60: break
    cols.append(('E', ds, s0, s1)); k += 1
west_n = sum(1 for c in cols if c[0] == 'W'); east_n = len(cols) - west_n
for kk, ds, s0, s1 in cols:
    i = int(round(abs(ds) / ((W1 - W0) if kk == 'W' else (E1 - E0))))
    n_out = west_n if kk == 'W' else east_n
    rows = 1 if i >= n_out else 2 if i >= n_out - 1 else 3          # narrowing to the ends
    d0 = row1_dt(s0, s1)
    for r in range(rows):
        put_tile(kk, ds, d0 + r * ROW); placed += 1
# behind the core: rows 2 and 3
core_cols = [('W', 0.0), ('E', -(E0 - W1) + 0.0)]
span = (E1 - W0)
s_cur = W0
seq = ['W', 'E']
j = 0
while s_cur < E1 - 20:
    kk = seq[j % 2]; a, b = (W0, W1) if kk == 'W' else (E0, E1)
    ds = s_cur - a
    for r in (1, 2):
        put_tile(kk, ds, r * ROW); placed += 1
    s_cur += (b - a); j += 1
print('tiles placed', placed)
# ---------------- the project's orange X walkway over the lagoon and the river, with two ring decks
orange = bpy.data.materials.get('Vermilion') or bpy.data.materials.new('Vermilion')
white = bpy.data.materials.get('Porcelain')
def walk(points_st, z0, z1, width=6.0, zmid=7.5):
    bm = bmesh.new()
    P = [w(s_, t_) for s_, t_ in points_st]
    n = len(P)
    L = [0.0]
    for i in range(1, n): L.append(L[-1] + math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]))
    rows = []; zs = []
    for i, p in enumerate(P):
        j = min(i + 1, n - 1); h = max(i - 1, 0)
        d = (P[j][0] - P[h][0], P[j][1] - P[h][1]); dl = math.hypot(*d) or 1
        nx_, ny_ = -d[1] / dl, d[0] / dl
        u = L[i] / L[-1]
        z = z0 + (z1 - z0) * u + (zmid - (z0 + z1) / 2) * math.sin(math.pi * u); zs.append(z)
        rows.append([bm.verts.new((p[0] + nx_ * width / 2 * sg, p[1] + ny_ * width / 2 * sg, z + dz)) for sg, dz in ((-1, 0), (1, 0), (1, -0.9), (-1, -0.9))])
    for a_, b_ in zip(rows[:-1], rows[1:]):
        for q in range(4):
            bm.faces.new((a_[q], a_[(q + 1) % 4], b_[(q + 1) % 4], b_[q]))
    me = bpy.data.meshes.new('orange_walk'); bm.to_mesh(me); bm.free(); me.materials.append(orange)
    ob = bpy.data.objects.new('orange_walk', me); col.objects.link(ob)
    # piers every 30 m
    for i in range(0, n, 15):
        p = P[i]; z = zs[i] - 0.9
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.6, depth=z + 0.5, location=(p[0], p[1], z / 2 - 0.25))
        pc = bpy.context.active_object; pc.data.materials.append(white); col.objects.link(pc) if pc.name not in col.objects else None
def ring(s_, t_, z, R=20.0, r=14.0):
    bm = bmesh.new(); c = w(s_, t_); N = 48
    outer = [bm.verts.new((c[0] + R * math.cos(2 * math.pi * k / N), c[1] + R * math.sin(2 * math.pi * k / N), z)) for k in range(N)]
    inner = [bm.verts.new((c[0] + r * math.cos(2 * math.pi * k / N), c[1] + r * math.sin(2 * math.pi * k / N), z)) for k in range(N)]
    ob_ = [bm.verts.new((v.co.x, v.co.y, z - 1.0)) for v in outer]; ib_ = [bm.verts.new((v.co.x, v.co.y, z - 1.0)) for v in inner]
    for k in range(N):
        k2 = (k + 1) % N
        bm.faces.new((outer[k], outer[k2], inner[k2], inner[k])); bm.faces.new((ob_[k], ib_[k], ib_[k2], ob_[k2]))
        f1 = bm.faces.new((outer[k], ob_[k], ob_[k2], outer[k2])); f2 = bm.faces.new((inner[k], inner[k2], ib_[k2], ib_[k]))
        f1.material_index = f2.material_index = 1            # (white deck, orange rim, as the walkway)
    me = bpy.data.meshes.new('ring_deck'); bm.to_mesh(me); bm.free(); me.materials.append(white); me.materials.append(orange)
    ob = bpy.data.objects.new('ring_deck', me); col.objects.link(ob)
    for k in range(0, 48, 8):
        a = 2 * math.pi * k / 48
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.7, depth=z, location=(c[0] + (R + r) / 2 * math.cos(a), c[1] + (R + r) / 2 * math.sin(a), z / 2 - 0.5))
        pc = bpy.context.active_object; pc.data.materials.append(white)
# V14's island sits at s 205 +- 140, t 188..240; the lagoon north of it up to t ~ 300.  The X: from the bank's
# promenade (t 300) over the lagoon to the island's two ends, and two long arms past it onto ring decks in the river.
SC = 205.0
TB = bank_hi(SC)
for sg in (-1, 1):
    walk([(SC + sg * (-60 + 120 * u), 305 - 120 * u) for u in np.linspace(0, 1, 40)], Z + 0.2, Z + 0.6, 7.0, Z + 7.0)
    walk([(SC + sg * (60 + 70 * u), 185 - 60 * u - 15 * math.sin(math.pi * u)) for u in np.linspace(0, 1, 30)], Z + 0.6, 6.5, 6.0, 8.5)
    ring(SC + sg * 150, 108, 6.5)
print('walkway added')
