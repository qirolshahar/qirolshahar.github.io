# exec'd at the end of compose.py: the road bridge as it was built (kun.uz / uzreport photos, Oct 2026): two slim white
# pylons standing at the deck's two edges near the Shirin bank, each an upside-down Y (two legs along the deck joined
# above it, then one mast), a fan of white cables from each to its own edge of the deck; a median barrier, steel
# guardrails and red-brown footways.
PTo = 70.0
BW = 29.8
pco = w(0.0, PTo)
killm = {'poʻlat_oq', 'sim', 'metall', 'beton_och', 'tilla_naqsh'}
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.data.users == 1 and o.name in killm]:
    bm = bmesh.new(); bm.from_mesh(o.data); M = o.matrix_world
    dead = []
    for f in bm.faces:
        c = M @ f.calc_center_median(); s_, t_ = to_st(c.x, c.y)
        if abs(s_) < 7.5 and abs(t_ - PTo) < 175 and (c.z > bridge_z(t_) + 0.6 or (abs(t_ - PTo) < 8 and c.z < bridge_z(t_))):
            dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(o.data); bm.free()
white = bpy.data.materials.get('poʻlat_oq'); steel = bpy.data.materials.get('metall'); conc = bpy.data.materials.get('beton_och')
red = bpy.data.materials.new('trotuar_qizil'); red.use_nodes = True
red.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.42, 0.2, 0.15, 1)
red.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.9
bm_all = {}
def B(mat):
    if mat.name not in bm_all: bm_all[mat.name] = (bmesh.new(), mat)
    return bm_all[mat.name][0]
def tube(mat, a, b, r, n=10):
    bm = B(mat); a = mathutils.Vector(a); b = mathutils.Vector(b); d = (b - a).normalized()
    u = d.orthogonal().normalized(); v = d.cross(u)
    ra = [bm.verts.new(a + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * r) for k in range(n)]
    rb = [bm.verts.new(b + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * r * 0.85) for k in range(n)]
    for k in range(n): bm.faces.new((ra[k], ra[(k + 1) % n], rb[(k + 1) % n], rb[k]))
def boxp(mat, p, half, z0, z1):
    bm = B(mat); vs = []
    for z in (z0, z1):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append(bm.verts.new((p[0] + sx * half[0], p[1] + sy * half[1], z)))
    for q in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([vs[i] for i in q])
def along(s0, t0, t1, z_off, mat, wd, ht, step=6.0):
    bm = B(mat)
    ts = np.arange(t0, t1 + 0.1, step)
    prev = None
    for t_ in ts:
        p = w(s0, t_); z = bridge_z(t_) + z_off
        d = (w(s0, t_ + 1)[0] - p[0], w(s0, t_ + 1)[1] - p[1]); n_ = (-d[1], d[0])
        ring_ = [bm.verts.new((p[0] + n_[0] * a, p[1] + n_[1] * a, z + h)) for a, h in ((-wd / 2, 0), (wd / 2, 0), (wd / 2, ht), (-wd / 2, ht))]
        if prev:
            for k in range(4): bm.faces.new((prev[k], prev[(k + 1) % 4], ring_[(k + 1) % 4], ring_[k]))
        prev = ring_
PT2 = bank_hi(0.0) - 30.0            # the pylons stand over the water by the Shirin bank
for sg in (-1, 1):
    sp = sg * (BW / 2 + 0.9)
    zd = bridge_z(PT2)
    top = w(sp, PT2)
    for lg in (-1, 1):
        foot = w(sp, PT2 + lg * 7.5)
        tube(white, (foot[0], foot[1], bridge_z(PT2 + lg * 7.5) - 0.5), (top[0], top[1], zd + 17.0), 0.75, 10)
    tube(white, (top[0], top[1], zd + 16.5), (top[0], top[1], zd + 47.0), 0.85, 10)
    boxp(conc, w(sp, PT2), (2.2, 2.2), -2.5, zd - 1.0)
    boxp(steel, top, (0.25, 0.25), zd + 47.0, zd + 48.2)
    for k in range(8):
        za = zd + 30.0 + k * 2.1
        for dirn in (-1, 1):
            dist = 20 + k * 16.0
            q = w(sg * (BW / 2 - 0.8), PT2 + dirn * dist)
            tube(white, (top[0], top[1], za), (q[0], q[1], bridge_z(PT2 + dirn * dist) + 1.2), 0.09, 5)
# median barrier, guardrails at the kerbs, red-brown footways
along(0.0, BT0 + 20, BT1 - 5, 0.0, conc, 0.6, 0.85)
for sg in (-1, 1):
    along(sg * 11.1, BT0 + 5, BT1 - 2, 0.6, steel, 0.12, 0.35)
    for t_ in np.arange(BT0 + 5, BT1 - 2, 4.0):
        p = w(sg * 11.1, t_); boxp(steel, p, (0.06, 0.06), bridge_z(t_), bridge_z(t_) + 0.75)
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.data.users == 1 and any(m and m.name == 'Paving' for m in o.data.materials)]:
    if red.name not in [m.name for m in o.data.materials if m]: o.data.materials.append(red)
    ri = len(o.data.materials) - 1
    M = o.matrix_world
    pi = [i for i, m in enumerate(o.data.materials) if m and m.name == 'Paving']
    for p in o.data.polygons:
        if p.material_index in pi:
            c = M @ p.center; s_, t_ = to_st(c.x, c.y)
            if abs(s_) < 15.5 and BT0 - 2 < t_ < BT1 + 2 and c.z > 1.0: p.material_index = ri
for nm, (bm, mat) in bm_all.items():
    me = bpy.data.meshes.new('bridge_' + nm); bm.to_mesh(me); bm.free(); me.materials.append(mat)
    sc.collection.objects.link(bpy.data.objects.new('bridge_' + nm, me))
print('real bridge built')
