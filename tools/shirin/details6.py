# exec'd after details5.py (V14 placed, before the quarters are cut): each block of flats gets its entrances (a canopy,
# a glass door, steps), balconies on its long fronts and its roof things (stair huts, air-conditioners); bus stops
# along the avenues.  Found from the model itself: the flat roofs, cell by cell, grouped into buildings.
from scipy import ndimage
# V14's own buildings, found once in V14's model (tools: walls facing out of a flat roof, 226 fronts, 3.3 km):
# (angle of the outward normal, offset, u0, u1, top) in V14's frame; and the flat roofs on a 1 m grid
FAC = np.load('/home/user/sc/facades.npy'); HR_ = np.load('/home/user/sc/HR.npy'); GX0_, GY0_ = -650.0, -250.0
porc = mat('Porcelain'); lime_ = mat('Limestone') if MAT.get('Limestone') else porc
door_g = mat('eshik_oyna', (0.1, 0.14, 0.18), 0.15, 0.6); bal_g = mat('balkon_shisha', (0.5, 0.6, 0.66), 0.2, 0.3)
steel_ = mat('Steel') if MAT.get('Steel') else steel
def obox(m, c, ax, ay, hx, hy, z0, z1):
    """a box in V14's frame, centred c, half sizes along ax and ay, from z0 to z1 above V14's ground"""
    bm = B(m); vs = []
    for z in (z0, z1):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            p = c + ax * sx * hx + ay * sy * hy; vs.append(bm.verts.new(V(p[0], p[1], z)))
    flip = ax[0] * ay[1] - ax[1] * ay[0] < 0
    for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): bm.faces.new([vs[i] for i in (q[::-1] if flip else q)])
n_ent = n_bal = n_roof = 0
for fi, (ang, off_, u0, u1, top) in enumerate(FAC):
    rng_ = random.Random(fi)
    n_ = np.array([math.cos(math.radians(ang)), math.sin(math.radians(ang))]); t_ = np.array([-n_[1], n_[0]])
    L_ = u1 - u0
    # entrances: one per 26 m of front, not straight onto a carriageway
    ne = max(1, int(L_ / 26))
    for k in range(ne):
        u = u0 + L_ * (k + 0.5) / ne
        w0 = n_ * off_ + t_ * u
        if ga(*(w0 + n_ * 3.0)): continue
        obox(porc, w0 + n_ * 0.9, t_, n_, 1.8, 0.9, 2.9, 3.08)              # canopy
        obox(steel_, w0 + n_ * 1.7 + t_ * 1.7, t_, n_, 0.04, 0.04, 0.3, 2.9)  # its posts
        obox(steel_, w0 + n_ * 1.7 - t_ * 1.7, t_, n_, 0.04, 0.04, 0.3, 2.9)
        obox(door_g, w0 + n_ * 0.06, t_, n_, 0.95, 0.06, 0.3, 2.5)          # glass door
        obox(lime_, w0 + n_ * 0.75, t_, n_, 1.4, 0.75, 0.0, 0.15)           # steps
        obox(lime_, w0 + n_ * 0.4, t_, n_, 1.4, 0.4, 0.15, 0.3)
        n_ent += 1
    # balconies on the blocks of flats (not on the tall ones): a slab and a glass rail, two bays in three
    if 8 < top < 40 and L_ >= 12:
        nf = int((top - 4.0) / 3.1); nb = int((L_ - 3) / 6.5)
        for f in range(1, nf + 1):
            z = 3.1 * f + 0.1
            for k in range(nb):
                if (k + f + fi) % 3 == 0: continue
                u = u0 + 1.5 + 6.5 * (k + 0.5)
                w0 = n_ * (off_ + 0.6) + t_ * u
                obox(porc, w0, t_, n_, 1.35, 0.6, z, z + 0.14)
                obox(bal_g, w0 + n_ * 0.57, t_, n_, 1.35, 0.03, z + 0.14, z + 1.05)
                obox(bal_g, w0 + t_ * 1.32, t_, n_, 0.03, 0.6, z + 0.14, z + 1.05)
                obox(bal_g, w0 - t_ * 1.32, t_, n_, 0.03, 0.6, z + 0.14, z + 1.05)
                n_bal += 1
# the roofs: a stair-exit hut on each flat roof and a few air-conditioners, kept off the edges
lev = np.round(HR_ / 1.5)
for L in np.unique(lev[HR_ > 0]):
    lab, n = ndimage.label(ndimage.binary_erosion(lev == L, iterations=2))
    for k in range(1, n + 1):
        jj, ii = np.nonzero(lab == k)
        if len(jj) < 40: continue
        rng_ = random.Random(int(L * 1000 + k)); zr = float(HR_[jj[0], ii[0]])
        ax_, ay_ = np.array([1.0, 0.0]), np.array([0.0, 1.0])
        sel = rng_.sample(range(len(jj)), min(len(jj), 1 + len(jj) // 120))
        for q, si in enumerate(sel):
            p = np.array([GX0_ + ii[si] + 0.5, GY0_ + jj[si] + 0.5])
            if q == 0: obox(porc, p, ax_, ay_, 1.6, 1.4, zr, zr + 2.7); obox(door_g, p + ay_ * 1.42, ax_, ay_, 0.5, 0.03, zr, zr + 2.1)
            else: obox(steel_, p, ax_, ay_, 0.5, 0.38, zr, zr + 0.8); obox(graph, p + ay_ * 0.39, ax_, ay_, 0.3, 0.02, zr + 0.2, zr + 0.65)
            n_roof += 1
print('entrances', n_ent, 'balconies', n_bal, 'roof things', n_roof)
# bus stops: a shelter (roof, glass back, bench, a sign) on the avenues' pavements, about every 260 m each way
n_bus = 0
for y in (-99.0, 187.0):
    for side in (-1, 1):
        for x in np.arange(-560.0 + (130 if side > 0 else 0), 560.0, 260.0):
            if any(abs(x - xc) < hw + 25 for (xc, yy, hw, *_ ) in XINGS if yy == y): continue
            yb = y + side * (HWA + 3.0)
            if ga(x, yb): continue
            c = np.array([x, yb]); ax_, ay_ = np.array([1.0, 0.0]), np.array([0.0, float(side)])
            obox(porc, c, ax_, ay_, 3.0, 1.2, AZ + 2.6, AZ + 2.75)
            obox(bal_g, c + ay_ * 1.1, ax_, ay_, 2.9, 0.03, AZ + 0.2, AZ + 2.6)
            for sx in (-1, 1): obox(steel_, c + ax_ * sx * 2.8 + ay_ * 1.05, ax_, ay_, 0.06, 0.06, AZ, AZ + 2.6)
            obox(lime_, c + ay_ * 0.6, ax_, ay_, 2.2, 0.25, AZ + 0.42, AZ + 0.5)
            obox(steel_, c + ax_ * 3.6 - ay_ * 0.5, ax_, ay_, 0.05, 0.05, AZ, AZ + 2.8)
            obox(sign_blue, c + ax_ * 3.6 - ay_ * 0.5, ax_, ay_, 0.3, 0.03, AZ + 2.3, AZ + 2.9)
            n_bus += 1
print('bus stops', n_bus)
for nm, (bm, m) in list(BMS.items()):
    bm.normal_update(); uvize(bm, 2.0)
    me = bpy.data.meshes.new('V13 | Bino ' + nm); bm.to_mesh(me); bm.free(); me.materials.append(m)
    col.objects.link(bpy.data.objects.new('V13 | Bino ' + nm, me))
BMS.clear()
