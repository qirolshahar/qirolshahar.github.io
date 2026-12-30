# exec'd by compose3.py after V14 is placed, before the quarters are cut: what a real street has and the model lacked:
# traffic lights at the crossroads, road signs, zebra crossings, street trees along the avenues.  Made in V14's own
# frame (x, y) and placed with V14, so the quarters copied along the lens carry them too.
ASPH = np.load('/home/user/sc/asph.npy')                   # V14's asphalt, 2 m cells, x -700..700, y -300..300
def ga(x, y):
    i = int((x + 700) / 2); j = int((y + 300) / 2)
    return bool(ASPH[max(0, j - 1):j + 2, max(0, i - 1):i + 2].any()) if 0 <= i < 700 and 0 <= j < 300 else False
def V(x, y, z):
    p = T @ mathutils.Vector((x, y, z)); return (p.x, p.y, p.z)
AZ = 0.11                                                  # V14's road surface above its ground
Y_AVE = [-99.0, -1.0, 104.0, 187.0]
XINGS = []
for y in Y_AVE:
    run = []
    for x in np.arange(-640.0, 620.0, 2.0):
        n_, s_ = ga(x, y + 18) and ga(x, y + 26), ga(x, y - 18) and ga(x, y - 26)
        if (n_ or s_) and ga(x, y): run.append((x, n_, s_))
        elif run:
            xc = float(np.mean([r[0] for r in run])); hw = max(5.0, (run[-1][0] - run[0][0]) / 2 + 1)
            XINGS.append((xc, y, hw, any(r[1] for r in run), any(r[2] for r in run), ga(xc + 20, y), ga(xc - 20, y)))
            run = []
print('crossroads', len(XINGS))
graph = mat('Graphite') if MAT.get('Graphite') else mat('qora_metall')
lamp_r, lamp_y, lamp_g = mat('Lamp.qizil', (0.9, 0.08, 0.05), 0.4), mat('Lamp.sariq', (0.95, 0.6, 0.05), 0.4), mat('Lamp.yashil', (0.1, 0.85, 0.3), 0.4)
sign_red, sign_white, sign_blue = mat('belgi_qizil', (0.75, 0.06, 0.06), 0.5), mat('belgi_oq', (0.92, 0.92, 0.9), 0.5), mat('belgi_kok', (0.05, 0.25, 0.65), 0.5)
zebra = mat('Porcelain')
def vbox(m, x, y, hx, hy, z0, z1):
    bm = B(m); vs = [bm.verts.new(V(x + sx * hx, y + sy * hy, z)) for z in (z0, z1) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): bm.faces.new([vs[i] for i in q])
def vcyl(m, x, y, r, z0, z1, n=8):
    bm = B(m)
    a_ = [bm.verts.new(V(x + r * math.cos(2 * math.pi * k / n), y + r * math.sin(2 * math.pi * k / n), z0)) for k in range(n)]
    b_ = [bm.verts.new(V(x + r * math.cos(2 * math.pi * k / n), y + r * math.sin(2 * math.pi * k / n), z1)) for k in range(n)]
    for k in range(n): bm.faces.new((a_[k], a_[(k + 1) % n], b_[(k + 1) % n], b_[k]))
def vdisc(m, x, y, z, r, nx, ny, n=12, dz=0.0):
    """a flat round sign facing (nx, ny)"""
    bm = B(m); ux, uy = -ny, nx
    vs = [bm.verts.new(V(x + ux * r * math.cos(2 * math.pi * k / n) + nx * dz, y + uy * r * math.cos(2 * math.pi * k / n) + ny * dz, z + r * math.sin(2 * math.pi * k / n))) for k in range(n)]
    bm.faces.new(vs)
def signal(x, y, dx, dy):
    """a traffic light at a corner (x, y), its arm reaching over the lanes in (dx, dy); heads face back along -arm's normal"""
    vcyl(graph, x, y, 0.12, AZ, AZ + 6.2)
    L = 4.5
    vbox(graph, x + dx * L / 2, y + dy * L / 2, abs(dx) * L / 2 + 0.06, abs(dy) * L / 2 + 0.06, AZ + 5.9, AZ + 6.05)
    hx, hy = x + dx * L, y + dy * L
    vbox(graph, hx, hy, 0.18 + abs(dy) * 0.05, 0.18 + abs(dx) * 0.05, AZ + 4.6, AZ + 5.9)
    fx, fy = dy, -dx                                       # the faces look along the road the arm crosses
    for k, m in enumerate((lamp_r, lamp_y, lamp_g)):
        for sg in (1, -1):
            vdisc(m, hx, hy, AZ + 5.62 - k * 0.42, 0.13, fx * sg, fy * sg, 10, 0.24)
    # the walkers' light, low on the pole
    vbox(graph, x, y, 0.16, 0.16, AZ + 2.4, AZ + 3.1)
    for sg in (1, -1):
        vdisc(lamp_r, x, y, AZ + 2.92, 0.09, dx * sg, dy * sg, 8, 0.18)
        vdisc(lamp_g, x, y, AZ + 2.6, 0.09, dx * sg, dy * sg, 8, 0.18)
def sign_round(x, y, nx, ny):
    vcyl(graph, x, y, 0.05, AZ, AZ + 2.9, 6)
    vdisc(sign_red, x, y, AZ + 2.55, 0.34, nx, ny, 14, 0.06); vdisc(sign_white, x, y, AZ + 2.55, 0.26, nx, ny, 14, 0.075)
def sign_walk(x, y, nx, ny):
    vcyl(graph, x, y, 0.05, AZ, AZ + 2.9, 6)
    bm = B(sign_blue); ux, uy = -ny, nx; c = (x + nx * 0.06, y + ny * 0.06)
    vs = [bm.verts.new(V(c[0] + ux * a, c[1] + uy * a, AZ + 2.55 + b)) for a, b in ((-0.3, -0.3), (0.3, -0.3), (0.3, 0.3), (-0.3, 0.3))]
    bm.faces.new(vs)
    bm = B(sign_white); c = (x + nx * 0.075, y + ny * 0.075)
    vs = [bm.verts.new(V(c[0] + ux * a, c[1] + uy * a, AZ + 2.55 + b)) for a, b in ((-0.22, -0.18), (0.22, -0.18), (0.0, 0.22))]
    bm.faces.new(vs)
def stripes(x0, y0, along_x, half_w):
    """a zebra crossing centred at (x0, y0), across a road whose length runs along x (along_x) or along y"""
    for k in np.arange(-half_w + 0.6, half_w - 0.4, 1.1):
        if along_x: vbox(zebra, x0, y0 + k, 2.0, 0.28, AZ + 0.005, AZ + 0.02)
        else: vbox(zebra, x0 + k, y0, 0.28, 2.0, AZ + 0.005, AZ + 0.02)
HWA = 9.0                                                  # the avenues' half width (V14 rows: 18 m)
nlights = 0
for (xc, y, hw, nN, nS, nE, nW) in XINGS:
    arms = [(0, 1) if nN else None, (0, -1) if nS else None, (1, 0) if nE else None, (-1, 0) if nW else None]
    arms = [a for a in arms if a]
    if len(arms) < 3: continue
    # zebra crossings over each arm, a little back from the crossing
    for (ax, ay) in arms:
        if ax: stripes(xc + ax * (hw + 4.5), y, False, HWA)
        else: stripes(xc, y + ay * (HWA + 4.5), True, hw)
    # a light at each corner, its arm over the lanes that come towards it (traffic keeps right)
    for (cx, cy) in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        px_, py_ = xc + cx * (hw + 2.0), y + cy * (HWA + 2.0)
        if not ga(px_, py_ + cy * 6) and not ga(px_ + cx * 6, py_):
            signal(px_, py_, -cx * (1 if cx == cy else 0), -cy * (1 if cx != cy else 0)); nlights += 1
        sign_walk(px_ + cx * 1.2, py_ - cy * 1.0, cx, 0); sign_round(px_ - cx * 1.0, py_ + cy * 1.2, 0, cy)
print('traffic lights', nlights)
# street trees: a row along both sides of each avenue, every 14 m, clear of the crossings
chinor_ = [o for o in col.objects if o.type == 'MESH' and o.data.users > 1 and o.name.startswith('Chinor')]
st_trees = 0
for y in (-99.0, 187.0):
    for side in (-1, 1):
        for x in np.arange(-610.0, 580.0, 14.0):
            if any(abs(x - xc) < hw + 14 for (xc, yy, hw, *_ ) in XINGS if yy == y): continue
            yt = y + side * (HWA + 7.5)
            if ga(x, yt): continue
            src_ = chinor_[st_trees % len(chinor_)]
            c = bpy.data.objects.new(src_.name, src_.data); col.objects.link(c)
            M = src_.matrix_world.copy(); p = T @ mathutils.Vector((x, yt, 0.0)); M.translation = p
            c.matrix_world = M @ mathutils.Matrix.Rotation(random.uniform(0, 6.3), 4, 'Z') @ mathutils.Matrix.Scale(random.uniform(0.9, 1.1), 4)
            st_trees += 1
print('street trees', st_trees)
for nm, (bm, m) in list(BMS.items()):
    bm.normal_update(); uvize(bm)
    me = bpy.data.meshes.new('V13 | Kocha ' + nm); bm.to_mesh(me); bm.free(); me.materials.append(m)
    col.objects.link(bpy.data.objects.new('V13 | Kocha ' + nm, me))
BMS.clear()
# hedges round the lawns of the courtyards and the fronts (a gap every few metres for the paths), so each yard has
# its edge; and a low railing where a lawn meets a road
hedge = mat('butazor', (0.15, 0.29, 0.09), 0.9)
rail_ = mat('Steel') if MAT.get('Steel') else steel
nh = 0
for o in [o for o in col.objects if o.type == 'MESH' and o.data.users == 1 and o.name.startswith(('01 | River and avenues', '02 | Gardens', '03.56.8'))]:
    mats_ = [m.name if m else '' for m in o.data.materials]
    if 'Lawn' not in mats_: continue
    li = mats_.index('Lawn'); M = o.matrix_world
    bm0 = bmesh.new(); bm0.from_mesh(o.data)
    for e in bm0.edges:
        lf = [f for f in e.link_faces if f.material_index == li]
        if len(lf) != 1 or e.calc_length() < 0.8: continue
        a, b = M @ e.verts[0].co, M @ e.verts[1].co
        if a.z < Z - 0.6 or abs(a.z - b.z) > 0.3: continue
        f = lf[0]; cc = M @ f.calc_center_median()
        mid = (a + b) / 2; inw = (cc - mid); inw.z = 0
        if inw.length < 1e-3: continue
        inw.normalize()
        L = (b - a).length; d = (b - a) / L
        x_, y_ = st_to_v14(*cst(mid.x, mid.y))
        near_road = ga(x_ - inw.x * 1.5, y_ - inw.y * 1.5) if False else False
        # pieces of 2.4 m with 1.2 m gaps
        u = 0.0
        while u < L - 0.6:
            u1 = min(L, u + 2.4)
            p0 = a + d * u + inw * 0.45; p1 = a + d * u1 + inw * 0.45
            q0 = p0 + inw * 0.6; q1 = p1 + inw * 0.6
            z0, z1 = max(a.z, b.z) - 0.02, max(a.z, b.z) + 0.55
            for (s0, s1) in ((p0, p1), (q1, q0)):
                quad(hedge, [(s0.x, s0.y, z0), (s1.x, s1.y, z0), (s1.x, s1.y, z1), (s0.x, s0.y, z1)])
            quad(hedge, [(p0.x, p0.y, z1), (p1.x, p1.y, z1), (q1.x, q1.y, z1), (q0.x, q0.y, z1)])
            nh += 1
            u = u1 + (1.2 if random.random() < 0.35 else 0.0)
    bm0.free()
print('hedge pieces', nh)
for nm, (bm, m) in list(BMS.items()):
    bm.normal_update(); uvize(bm, 1.5)
    me = bpy.data.meshes.new('V13 | Butazor ' + nm); bm.to_mesh(me); bm.free(); me.materials.append(m)
    col.objects.link(bpy.data.objects.new('V13 | Butazor ' + nm, me))
BMS.clear()
