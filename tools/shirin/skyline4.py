# exec'd by compose3.py: what the project shows and V14 had not built: the skyline of glass towers behind the core on
# its axis (the tallest a curved, tapering blade), the domed metro station over the rail on the axis, a train.
skc = coll('skyline')
GL = {}
for nm, c in (('Ice', (0.56, 0.7, 0.8)), ('Navy', (0.3, 0.42, 0.56)), ('Smoke', (0.46, 0.5, 0.55)), ('Champagne', (0.74, 0.67, 0.55))):
    GL[nm] = mat(nm + '.tw', c, 0.04, 0.9)
fin = mat('Porcelain'); lime = mat('Limestone') if MAT.get('Limestone') else fin
AXS = 205.0                                        # V14's axis (x 0) in the core's s
TZ = (T0 + 2 * ROW - 373.0 + 0.0, T0 + 2 * ROW)    # the band behind the core: t 947..1320
def ring_pts(kind, u, a, b, rot):
    """footprint at height fraction u: rounded rectangle / ellipse / almond, a by b (half sizes)"""
    pts = []
    N = 28
    for k in range(N):
        th = 2 * math.pi * k / N
        if kind == 'round': x, y = a * math.cos(th), b * math.sin(th)
        elif kind == 'almond':
            x = a * math.cos(th); y = b * math.sin(th) * (1 - 0.55 * abs(math.cos(th)) ** 1.5)
        else:
            cx, cy = math.cos(th), math.sin(th); p = 6.0
            x = a * math.copysign(abs(cx) ** (2 / p), cx); y = b * math.copysign(abs(cy) ** (2 / p), cy)
        pts.append((x * math.cos(rot) - y * math.sin(rot), x * math.sin(rot) + y * math.cos(rot)))
    return pts
def tower(s, t, kind, a, b, H, glass, taper=0.0, curve=0.0, twist=0.0, podium=True):
    c = cw(s, t); ang = C.ANGC
    bm = B(GL[glass]); rows = []
    nz = max(8, int(H / 12))
    for i in range(nz + 1):
        u = i / nz
        k = 1.0 - taper * u ** 1.6
        sh = curve * (u ** 2) * a              # the blade bends over towards its sharp edge
        pts = ring_pts(kind, u, a * k, b * (1.0 - 0.45 * taper * u ** 2.2), ang + twist * u)
        z = Z + (6.0 if podium else 0.0) + (H - 6.0) * u
        rows.append([bm.verts.new((c[0] + x + sh * math.cos(ang), c[1] + y + sh * math.sin(ang), z)) for x, y in pts])
    for r0, r1 in zip(rows[:-1], rows[1:]):
        for k in range(len(r0)): bm.faces.new((r0[k], r0[(k + 1) % len(r0)], r1[(k + 1) % len(r0)], r1[k]))
    bm.faces.new(rows[-1])
    # white spandrel fins every 3 floors
    fb = B(fin)
    for i in range(1, nz):
        if i % 1: continue
        r = rows[i]
        cc = sum((v.co for v in r), mathutils.Vector()) / len(r)
        outer = [fb.verts.new(cc + (v.co - cc) * 1.025) for v in r]
        inner = [fb.verts.new(v.co) for v in r]
        for k in range(len(r)): fb.faces.new((inner[k], inner[(k + 1) % len(r)], outer[(k + 1) % len(r)], outer[k]))
    if podium:
        pts = ring_pts('rect', 0, a + 9, b + 9, ang)
        pb = B(lime); lo_ = [pb.verts.new((c[0] + x, c[1] + y, Z)) for x, y in pts]; hi_ = [pb.verts.new((c[0] + x, c[1] + y, Z + 6.0)) for x, y in pts]
        for k in range(len(pts)): pb.faces.new((lo_[k], lo_[(k + 1) % len(pts)], hi_[(k + 1) % len(pts)], hi_[k]))
        pb.faces.new(hi_)
        gb = B(GL['Navy']); lo2 = [gb.verts.new((c[0] + x * 1.003, c[1] + y * 1.003, Z + 0.4)) for x, y in pts]; hi2 = [gb.verts.new((c[0] + x * 1.003, c[1] + y * 1.003, Z + 4.8)) for x, y in pts]
        for k in range(len(pts)): gb.faces.new((lo2[k], lo2[(k + 1) % len(pts)], hi2[(k + 1) % len(pts)], hi2[k]))
SKY = [  # s, t, kind, a, b, height, glass, taper, curve, twist
    (AXS, 1150.0, 'almond', 26.0, 15.0, 252.0, 'Ice', 0.75, 0.35, 0.0),
    (AXS - 95, 1205.0, 'rect', 17.0, 17.0, 205.0, 'Navy', 0.0, 0.0, 0.0),
    (AXS + 95, 1205.0, 'rect', 17.0, 17.0, 198.0, 'Smoke', 0.0, 0.0, 0.0),
    (AXS - 190, 1235.0, 'rect', 19.0, 15.0, 176.0, 'Ice', 0.0, 0.0, 0.0),
    (AXS + 190, 1235.0, 'round', 17.0, 17.0, 184.0, 'Champagne', 0.0, 0.0, 0.0),
    (AXS - 290, 1220.0, 'rect', 16.0, 16.0, 160.0, 'Smoke', 0.0, 0.0, 0.0),
    (AXS + 290, 1215.0, 'rect', 18.0, 15.0, 166.0, 'Navy', 0.15, 0.0, 0.25),
    (AXS + 380, 1180.0, 'rect', 16.0, 16.0, 142.0, 'Ice', 0.0, 0.0, 0.0),
    (AXS - 120, 1030.0, 'round', 21.0, 21.0, 118.0, 'Navy', 0.0, 0.0, 0.0),
    (AXS + 120, 1030.0, 'round', 21.0, 21.0, 124.0, 'Navy', 0.0, 0.0, 0.0),
    (AXS - 235, 1060.0, 'rect', 22.0, 13.0, 138.0, 'Smoke', 0.0, 0.0, 0.0),
    (AXS + 235, 1060.0, 'rect', 22.0, 13.0, 132.0, 'Ice', 0.0, 0.0, 0.0),
    (AXS - 320, 1010.0, 'rect', 14.0, 22.0, 104.0, 'Champagne', 0.0, 0.0, 0.0),
    (AXS + 330, 1020.0, 'rect', 14.0, 22.0, 110.0, 'Smoke', 0.0, 0.0, 0.0),
    (AXS + 60, 1110.0, 'round', 12.0, 12.0, 150.0, 'Champagne', 0.0, 0.0, 0.0),
]
for row in SKY: tower(*row)
# the ground of that band: lawn, a paved plaza on the axis, streets between the towers, trees
s0b, s1b = TOWERS
quad(lawn, [(*cw(s0b, TZ[0]), Z - 0.04), (*cw(s1b, TZ[0]), Z - 0.04), (*cw(s1b, TZ[1]), Z - 0.04), (*cw(s0b, TZ[1]), Z - 0.04)])
for (sa, sb, ta, tb) in ((s0b, s1b, TZ[0], TZ[0] + 16), (s0b, s1b, TZ[1] - 14, TZ[1]), (AXS - 40, AXS + 40, TZ[0], TZ[1] - 14)):
    quad(paving, [(*cw(sa, ta), Z - 0.01), (*cw(sb, ta), Z - 0.01), (*cw(sb, tb), Z - 0.01), (*cw(sa, tb), Z - 0.01)])
for sm in (AXS - 160, AXS + 160, AXS - 340, AXS + 340):
    if s0b < sm < s1b:
        quad(asph, [(*cw(sm - 7, TZ[0] + 16), Z + 0.0), (*cw(sm + 7, TZ[0] + 16), Z + 0.0), (*cw(sm + 7, TZ[1] - 14), Z + 0.0), (*cw(sm - 7, TZ[1] - 14), Z + 0.0)])
for (sa, sb, ta, tb) in ((s0b, s0b + 1, TZ[0], TZ[1]), (s1b - 1, s1b, TZ[0], TZ[1]), (s0b, s1b, TZ[1] - 1, TZ[1])):
    pass
for k in range(260):
    s_, t_ = random.uniform(s0b + 10, s1b - 10), random.uniform(TZ[0] + 20, TZ[1] - 20)
    if any(math.hypot(s_ - r[0], t_ - r[1]) < max(r[3], r[4]) + 14 for r in SKY): continue
    if abs(s_ - AXS) < 42 or any(abs(s_ - sm) < 10 for sm in (AXS - 160, AXS + 160, AXS - 340, AXS + 340)): continue
    src_ = random.choice(chinor); e, n = cw(s_, t_)
    o_ = bpy.data.objects.new(src_.name, src_.data); skc.objects.link(o_)
    M = src_.matrix_world.copy(); M.translation = mathutils.Vector((e, n, Z))
    o_.matrix_world = M @ mathutils.Matrix.Rotation(random.uniform(0, 6.3), 4, 'Z') @ mathutils.Matrix.Scale(random.uniform(0.8, 1.15), 4)
for (sa, ta, sb, tb) in ((s0b, TZ[1], s1b, TZ[1]),):
    a, b = cw(sa, ta), cw(sb, tb)
    quad(quay, [(a[0], a[1], land_b(*a) - 0.4), (b[0], b[1], land_b(*b) - 0.4), (b[0], b[1], Z - 0.03), (a[0], a[1], Z - 0.03)])
# ---------------- the metro station: an oval dome of diamond panels over the rail on the axis, a concourse ring
silver = mat('Pearl aluminium') if MAT.get('Pearl aluminium') else mat('kumush_panel', (0.78, 0.8, 0.83), 0.3, 0.7)
dark = GL['Navy']
cs_ = cw(*ST_C)
A_, B_ = 46.0, 22.0
def ell(u, sx=1.0):
    return [(cs_[0] + sx * (A_ * math.cos(th) * C.NB[0] + B_ * math.sin(th) * C.DB[0]), cs_[1] + sx * (A_ * math.cos(th) * C.NB[1] + B_ * math.sin(th) * C.DB[1])) for th in u]
th = [2 * math.pi * k / 64 for k in range(64)]
# concourse: dark glass drum under the deck ring
base = ell(th, 0.78)
for k in range(64):
    a, b = base[k], base[(k + 1) % 64]
    quad(dark, [(a[0], a[1], Z), (b[0], b[1], Z), (b[0], b[1], Z + 5.0), (a[0], a[1], Z + 5.0)])
ring_o = ell(th, 1.02); ring_i = ell(th, 0.72)
for k in range(64):
    k2 = (k + 1) % 64
    quad(white, [(*ring_o[k], Z + 5.0), (*ring_o[k2], Z + 5.0), (*ring_i[k2], Z + 5.0), (*ring_i[k], Z + 5.0)])
    quad(white, [(*ring_o[k], Z + 6.2), (*ring_o[k2], Z + 6.2), (*ring_i[k2], Z + 6.2), (*ring_i[k], Z + 6.2)])
    quad(white, [(*ring_o[k], Z + 5.0), (*ring_o[k2], Z + 5.0), (*ring_o[k2], Z + 6.2), (*ring_o[k], Z + 6.2)])
# the dome: faceted shell (each quad split into two triangles, pushed alternately: the diamond panels), with arched
# openings where the rail goes through
NU, NV = 64, 10
def dome_p(k, v, bump):
    thv = 2 * math.pi * k / NU; ph = (math.pi / 2) * v / NV
    r = math.cos(ph) * (1.0 + bump); h = math.sin(ph)
    x = A_ * r * math.cos(thv); y = B_ * r * math.sin(thv)
    return (cs_[0] + x * C.NB[0] + y * C.DB[0], cs_[1] + x * C.NB[1] + y * C.DB[1], Z + 6.2 + 15.5 * h * (1.0 + bump))
db = B(silver)
for v in range(NV):
    for k in range(NU):
        thv = 2 * math.pi * (k + 0.5) / NU
        # the rail's arch: open at both ends of the long axis, up to 11 m
        if abs(math.cos(thv)) > 0.93 and v < 6: continue
        p00, p10 = dome_p(k, v, 0), dome_p(k + 1, v, 0); p01, p11 = dome_p(k, v + 1, 0), dome_p(k + 1, v + 1, 0)
        cen = dome_p(k + 0.5, v + 0.5, 0.035 if (k + v) % 2 else 0.0)
        vs = [db.verts.new(p) for p in (p00, p10, p11, p01, cen)]
        for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)): db.faces.new((vs[a], vs[b], vs[4]))
# ---------------- a white train on the rail by the station
rail_z = Z + 4.1
train_w = mat('poyezd') ; train_g = mat('poyezd_oyna')
for car in range(6):
    s_ = ST_C[0] - 75 + car * 21.0
    c0 = cw(s_, ST_C[1] - 2.0)
    box(train_w, c0, 10.0, 1.5, rail_z, rail_z + 3.6, C.ANGC)
    box(train_g, cw(s_, ST_C[1] - 2.0), 9.6, 1.52, rail_z + 1.7, rail_z + 2.8, C.ANGC)
flush('sky_', skc)
print('skyline, station, train built')
