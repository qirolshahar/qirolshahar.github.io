# exec'd by compose3.py: the bridge as built (photos: two slim white upside-down-Y pylons at the deck's edges near the
# Shirin bank, fans of cables), on its real line; its south viaduct from the airport road over the M37; the left ramp
# from the M37 (the game's road) onto it; the M37 on east; the project's orange X walkway with its ring decks.
bc = coll('bridge')
ge = road['ground_end']; ra0, ra1 = road['ramp']
M37E = np.load('/home/user/sr2/m37_e.npy')
_m37st = np.array([C.g2st(*p) for p in M37E])
def m37_t(s): return float(np.interp(s, _m37st[:, 0], _m37st[:, 1]))
T_M37 = m37_t(0.0)
def under(e, n):
    """what a pier stands on: the river bed in the water, else the land"""
    rs, rt = RF.to_st(e, n)
    if RF.bank_lo(rs) - 2 < rt < RF.bank_hi(rs) + 2: return -1.2
    cs_, ct_ = cst(e, n)
    if in_lake(cs_, ct_, 1.0): return LAKE_Z - 0.4
    return land_b(e, n) - 0.3
HW, FW = 11.5, 14.3                 # carriageway half width, footway's outer edge; parapet to BW/2
RAMP_GAP = (118.0, 206.0)           # the west footway and parapet open where the ramp comes in
RAMP_GAP_E = (100.0, 182.0)         # and the east ones where the right ramp leaves, down to the M37 east
ts = np.arange(BT0, BT1 + 0.01, 3.0)
def P3(s, t, dz=0.0): e, n = cw(s, t); return (e, n, bridge_z(t) + dz)
strip(asph, [(P3(-HW, t), P3(HW, t)) for t in ts])
for sg in (-1, 1):
    gp = RAMP_GAP if sg < 0 else RAMP_GAP_E
    for seg in [ts[ts <= gp[0]], ts[ts >= gp[1]]]:
        if len(seg) < 2: continue
        strip(red, [(P3(sg * HW, t, 0.18), P3(sg * FW, t, 0.18)) for t in seg] if sg > 0 else [(P3(sg * FW, t, 0.18), P3(sg * HW, t, 0.18)) for t in seg])
        strip(conc, [(P3(sg * HW, t, 0.0), P3(sg * HW, t, 0.18)) for t in seg] if sg < 0 else [(P3(sg * HW, t, 0.18), P3(sg * HW, t, 0.0)) for t in seg])
        # parapet: inner face, top, outer fascia down to the deck's soffit
        strip(conc, [(P3(sg * FW, t, 0.18), P3(sg * FW, t, 1.25)) for t in seg] if sg < 0 else [(P3(sg * FW, t, 1.25), P3(sg * FW, t, 0.18)) for t in seg])
        strip(conc, [(P3(sg * FW, t, 1.25), P3(sg * BW / 2, t, 1.25)) for t in seg] if sg > 0 else [(P3(sg * BW / 2, t, 1.25), P3(sg * FW, t, 1.25)) for t in seg])
        strip(white, [(P3(sg * BW / 2, t, 1.25), P3(sg * BW / 2, t, -1.9)) for t in seg] if sg > 0 else [(P3(sg * BW / 2, t, -1.9), P3(sg * BW / 2, t, 1.25)) for t in seg])
        strip(steel, [(P3(sg * (FW - 0.1), t, 1.25), P3(sg * (FW - 0.1), t, 1.55)) for t in seg])
strip(conc, [(P3(BW / 2, t, -1.9), P3(-BW / 2, t, -1.9)) for t in ts])
# where the ramp's lanes join, the deck's west edge is the ramp's own
for t in np.arange(BT0 + 20, BT1 - 5, 3.0):           # median barrier
    if RAMP_GAP[0] - 40 < t < RAMP_GAP[1] + 60: continue
    box(conc, cw(0.0, t + 1.5), 0.3, 1.5, bridge_z(t), bridge_z(t) + 0.85, C.ANGC)
for sg in (-1, 1):                                       # guardrails along the kerbs
    for t in np.arange(BT0 + 5, BT1 - 2, 4.0):
        if (RAMP_GAP if sg < 0 else RAMP_GAP_E)[0] - 10 < t < (RAMP_GAP if sg < 0 else RAMP_GAP_E)[1]: continue
        box(steel, cw(sg * 11.1, t), 0.06, 0.06, bridge_z(t), bridge_z(t) + 0.75)
    for seg in [ts[ts <= (RAMP_GAP if sg < 0 else RAMP_GAP_E)[0] - 10], ts[ts >= (RAMP_GAP if sg < 0 else RAMP_GAP_E)[1]]]:
        strip(steel, [(P3(sg * 11.1, t, 0.55), P3(sg * 11.1, t, 0.8)) for t in seg])
# lamp posts every 36 m, both edges
lampm = mat('chiroq')
for sg in (-1, 1):
    for t in np.arange(BT0 + 18, BT1 - 10, 36.0):
        if (RAMP_GAP if sg < 0 else RAMP_GAP_E)[0] - 5 < t < (RAMP_GAP if sg < 0 else RAMP_GAP_E)[1] + 5: continue
        e, n = cw(sg * (FW - 0.4), t); z = bridge_z(t) + 0.18
        cyl(steel, (e, n), 0.12, z, z + 10.0, 6, 0.08)
        e2, n2 = cw(sg * (FW - 2.2), t); box(lampm, (e2, n2), 0.9, 0.25, z + 9.8, z + 10.1, C.ANGC)
# piers (two round columns and a cap), none over the M37; where the deck is low an embankment with walls
PT2 = (C.bank_t(0.0, 'hi') or 256.0) - 30.0
for t in np.arange(BT0 + 50, BT1 - 25, 38.0):
    if abs(t - T_M37) < 18 or abs(t - PT2) < 14: continue
    zt = bridge_z(t) - 1.9
    zb = min(under(*cw(-7.0, t)), under(*cw(7.0, t)))
    if zt - zb < 3.0: continue
    for sg in (-1, 1): cyl(conc, cw(sg * 7.0, t), 1.1, zb, zt - 1.0, 14)
    box(conc, cw(0.0, t), 10.5, 1.4, zt - 1.0, zt, C.ANGC)
for t0, t1 in zip(ts[:-1], ts[1:]):
    for sg in (-1, 1):
        a, b = cw(sg * BW / 2, t0), cw(sg * BW / 2, t1)
        za, zb_ = land_b(*a) - 0.3, land_b(*b) - 0.3
        if bridge_z(t0) - 1.9 - za < 3.2 and not (RF.bank_lo(RF.to_st(*a)[0]) - 30 < RF.to_st(*a)[1] < RF.bank_hi(RF.to_st(*a)[0]) + 25):
            q = [(a[0], a[1], za), (b[0], b[1], zb_), (b[0], b[1], bridge_z(t1) - 1.9), (a[0], a[1], bridge_z(t0) - 1.9)]
            quad(quay, q if sg > 0 else q[::-1])
# the two pylons by the Shirin bank: upside-down Y at each edge, a fan of cables to its own edge
for sg in (-1, 1):
    sp = sg * (BW / 2 + 0.9)
    zd = bridge_z(PT2); top = cw(sp, PT2)
    for lg in (-1, 1):
        foot = cw(sp, PT2 + lg * 7.5)
        tube(white, (foot[0], foot[1], -1.2), (top[0], top[1], zd + 17.0), 0.85, 12)
    tube(white, (top[0], top[1], zd + 16.5), (top[0], top[1], zd + 47.0), 0.9, 12)
    box(conc, cw(sp, PT2), 3.0, 9.5, -1.5, 0.4, C.ANGC)
    box(steel, top, 0.3, 0.3, zd + 47.0, zd + 48.4)
    for k in range(9):
        za = zd + 28.0 + k * 2.1
        for dirn in (-1, 1):
            dist = 18 + k * 15.0
            q = cw(sg * (BW / 2 - 0.6), PT2 + dirn * dist)
            tube(white, (top[0], top[1], za), (q[0], q[1], bridge_z(PT2 + dirn * dist) + 1.3), 0.09, 5)
# ---------------- the left ramp: the game's road itself, from the M37's north lanes up onto the deck's west lanes
RLb = np.c_[RL[:, 0] - OX, OZ - RL[:, 2], RL[:, 1] - Y0]
seg_ = RLb[ra0:ra1 + 1:2]
HR = 7.7
lr, ll = [], []
for i in range(len(seg_)):
    j0, j1 = max(i - 1, 0), min(i + 1, len(seg_) - 1)
    d = seg_[j1, :2] - seg_[j0, :2]; d /= np.linalg.norm(d); n_ = np.array([-d[1], d[0]])
    p = seg_[i]
    L = (p[0] + n_[0] * HR, p[1] + n_[1] * HR, p[2] - 0.02); Rr = (p[0] - n_[0] * HR, p[1] - n_[1] * HR, p[2] - 0.02)
    ll.append(L); lr.append(Rr)
strip(asph, list(zip(ll, lr)))
for side, pts in ((1, ll), (-1, lr)):
    inside_deck = [abs(cst(q[0], q[1])[0]) < BW / 2 + 0.5 and cst(q[0], q[1])[1] > 0 for q in pts]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        if side < 0 and (inside_deck[i] or inside_deck[i + 1]): continue
        za, zb_ = land_b(a[0], a[1]) - 0.3, land_b(b[0], b[1]) - 0.3
        lo_a, lo_b = (max(za, a[2] - 1.5), max(zb_, b[2] - 1.5))
        q = [(a[0], a[1], lo_a), (b[0], b[1], lo_b), (b[0], b[1], b[2] + 1.0), (a[0], a[1], a[2] + 1.0)]
        quad(white if a[2] - za > 2.5 else quay, q if side > 0 else q[::-1])
        quad(conc, [(a[0], a[1], a[2] + 1.0), (b[0], b[1], b[2] + 1.0), (b[0], b[1], b[2] + 1.05), (a[0], a[1], a[2] + 1.05)])
for i in range(0, len(seg_), 15):
    p = seg_[i]; zb = land_b(p[0], p[1]) - 0.3
    if p[2] - 1.5 - zb > 3.0 and cst(p[0], p[1])[1] < 120: cyl(conc, (p[0], p[1]), 1.0, zb, p[2] - 1.5, 12)
strip(conc, [((a[0], a[1], max(a[2] - 1.5, land_b(a[0], a[1]))), (b[0], b[1], max(b[2] - 1.5, land_b(b[0], b[1])))) for a, b in zip(lr, ll)])
# ---------------- the right ramp (as built): off the deck's east lanes, down to the M37's lanes east
def right_ramp():
    m_end = m37_t(240.0) + 6.0
    p0, p1, p2, p3 = np.array([8.0, 180.0]), np.array([10.0, 95.0]), np.array([55.0, m_end]), np.array([230.0, m_end])
    us = np.linspace(0, 1, 140)
    Q = [(1 - u) ** 3 * p0 + 3 * (1 - u) ** 2 * u * p1 + 3 * (1 - u) * u * u * p2 + u ** 3 * p3 for u in us]
    L_ = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(Q[:-1], Q[1:])])]
    pts = []
    u_off = next(l / L_[-1] for q, l in zip(Q, L_) if q[0] > 18.0)       # where it is clear of the deck
    for q, l in zip(Q, L_):
        e, n = cw(*q); u = l / L_[-1]
        z0 = bridge_z(q[1]) - 0.02; zl = land_b(e, n) + 0.36
        k = float(np.clip((u - u_off) / (0.92 - u_off), 0, 1)); k = k * k * (3 - 2 * k)
        pts.append((e, n, z0 + (zl - z0) * k, q))
    lr, ll = [], []
    for i in range(len(pts)):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        d = np.array([b[0] - a[0], b[1] - a[1]]); d /= np.linalg.norm(d); nn = np.array([-d[1], d[0]])
        e, n, z, q = pts[i]
        ll.append((e + nn[0] * HR, n + nn[1] * HR, z)); lr.append((e - nn[0] * HR, n - nn[1] * HR, z))
    strip(asph, list(zip(ll, lr)))
    for side, pp in ((1, ll), (-1, lr)):
        for i in range(len(pp) - 1):
            a, b = pp[i], pp[i + 1]
            q = pts[i][3]
            if abs(q[0]) < BW / 2 + 0.5 and q[1] > 100: continue          # (still on the deck)
            za, zb_ = land_b(a[0], a[1]) - 0.3, land_b(b[0], b[1]) - 0.3
            qd = [(a[0], a[1], max(za, a[2] - 1.5)), (b[0], b[1], max(zb_, b[2] - 1.5)), (b[0], b[1], b[2] + 1.0), (a[0], a[1], a[2] + 1.0)]
            quad(white if a[2] - za > 2.5 else quay, qd)
    for i in range(0, len(pts), 14):
        e, n, z, q = pts[i]; zb = land_b(e, n) - 0.3
        if z - 1.5 - zb > 3.0 and not (abs(q[0]) < BW / 2 + 1 and q[1] > 100): cyl(conc, (e, n), 1.0, zb, z - 1.5, 12)
right_ramp()
# ---------------- the M37 on east of the ramp's foot (the game draws it up to there), six lanes and their lines
mline = [p for p in _m37st if p[0] > -330 and p[0] < 690]
mline = np.array([C.st2g(*q) for q in mline])
mb = np.c_[mline[:, 0] - OX, OZ - mline[:, 1]]
from scipy.interpolate import interp1d
dl = np.r_[0, np.cumsum(np.linalg.norm(np.diff(mb, axis=0), axis=1))]
fx = interp1d(dl, mb, axis=0)
MB = fx(np.arange(0, dl[-1], 4.0))
MB = np.array([np.convolve(np.pad(MB[:, c], 6, mode='edge'), np.ones(13) / 13, 'valid') for c in range(2)]).T
wline = mat('Porcelain')
rows_ = []
for i in range(len(MB)):
    j0, j1 = max(i - 1, 0), min(i + 1, len(MB) - 1)
    d = MB[j1] - MB[j0]; d /= np.linalg.norm(d); n_ = np.array([-d[1], d[0]])
    z = land_b(*MB[i]) + 0.36
    rows_.append((MB[i], n_, z))
strip(asph, [((*(p + n_ * 11.5), z), (*(p - n_ * 11.5), z)) for p, n_, z in rows_])
for off_, dash in ((0.0, False), (3.7, True), (-3.7, True), (7.4, True), (-7.4, True), (10.9, False), (-10.9, False)):
    for i in range(len(rows_) - 1):
        if dash and i % 3: continue
        (p, n_, z), (p2, n2, z2) = rows_[i], rows_[i + 1]
        w_ = 0.12 if off_ != 0.0 else 0.3
        quad(wline, [(*(p + n_ * (off_ - w_)), z + 0.02), (*(p2 + n2 * (off_ - w_)), z2 + 0.02), (*(p2 + n2 * (off_ + w_)), z2 + 0.02), (*(p + n_ * (off_ + w_)), z + 0.02)])
# a strip of road on the platform from the deck's end to the V14 street
strip(asph, [((*cw(-8.0, t), Z + 0.01), (*cw(8.0, t), Z + 0.01)) for t in np.arange(BT1 - 4, T0 + 14, 3.0)])
flush('bridge_', bc)
# ---------------- the project's orange X walkway from the park over the quay to two ring decks on the water
orange = MAT.get('Vermilion'); porc = MAT.get('Porcelain')
SC_X = 205.0
def walkway(pts_st, z0, z1, zmid, width=6.5):
    P = [cw(s_, t_) for s_, t_ in pts_st]; n = len(P)
    L = [0.0]
    for i in range(1, n): L.append(L[-1] + math.dist(P[i], P[i - 1]))
    rows = []; zs = []
    for i, p in enumerate(P):
        j, h = min(i + 1, n - 1), max(i - 1, 0)
        d = (P[j][0] - P[h][0], P[j][1] - P[h][1]); dl_ = math.hypot(*d) or 1
        nx_, ny_ = -d[1] / dl_, d[0] / dl_
        u = L[i] / L[-1]; z = z0 + (z1 - z0) * u + (zmid - (z0 + z1) / 2) * math.sin(math.pi * u); zs.append(z)
        rows.append([(p[0] + nx_ * width / 2 * sg, p[1] + ny_ * width / 2 * sg, z + dz) for sg, dz in ((-1, 0), (1, 0), (1, -0.9), (-1, -0.9))])
    for a_, b_ in zip(rows[:-1], rows[1:]):
        for q in range(4): quad(orange if q in (0, 2) else porc, [a_[q], a_[(q + 1) % 4], b_[(q + 1) % 4], b_[q]])
        for sg_i in (0, 1):
            quad(porc, [a_[sg_i], b_[sg_i], (b_[sg_i][0], b_[sg_i][1], b_[sg_i][2] + 1.1), (a_[sg_i][0], a_[sg_i][1], a_[sg_i][2] + 1.1)])
    for i in range(0, n, 12):
        p = P[i]; cyl(porc, p, 0.6, under(*p), zs[i] - 0.9, 10)
def ring_deck(s_, t_, z, R=20.0, r=14.0, N=48):
    c = cw(s_, t_)
    for k in range(N):
        a0, a1 = 2 * math.pi * k / N, 2 * math.pi * (k + 1) / N
        o0 = (c[0] + R * math.cos(a0), c[1] + R * math.sin(a0)); o1 = (c[0] + R * math.cos(a1), c[1] + R * math.sin(a1))
        i0 = (c[0] + r * math.cos(a0), c[1] + r * math.sin(a0)); i1 = (c[0] + r * math.cos(a1), c[1] + r * math.sin(a1))
        quad(porc, [(*o0, z), (*o1, z), (*i1, z), (*i0, z)])
        quad(orange, [(*o0, z - 1.0), (*o1, z - 1.0), (*o1, z), (*o0, z)])
        quad(orange, [(*i1, z - 1.0), (*i0, z - 1.0), (*i0, z), (*i1, z)])
        quad(porc, [(*o0, z), (*o1, z), (*o1, z + 1.1), (*o0, z + 1.1)])
    for k in range(0, N, 8):
        a = 2 * math.pi * k / N; cyl(porc, (c[0] + (R + r) / 2 * math.cos(a), c[1] + (R + r) / 2 * math.sin(a)), 0.7, -1.2, z - 1.0, 10)
TBX = C.bank_t(SC_X, 'hi') or 290.0
TLO = C.bank_t(SC_X, 'lo') or 150.0
# the X from the quarters' shore over the lake to the island, and on from the island to two ring decks on the water
for sg in (-1, 1):
    a = (ISL_C + sg * 110.0, lake_span(ISL_C + sg * 110.0)[1] + 4.0); b = (ISL_C - sg * 55.0, isl_span(ISL_C - sg * 55.0)[1] - 6.0)
    walkway([(a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u) for u in np.linspace(0, 1, 50)], Z + 0.2, Z + 0.2, Z + 6.5)
    rs_ = ISL_C + sg * 150.0; Lr, Ir = lake_span(rs_), isl_span(rs_)
    rc = (rs_, (Lr[0] + Ir[0]) / 2)
    i0 = (ISL_C + sg * 70.0, isl_span(ISL_C + sg * 70.0)[0] + 6.0)
    walkway([(i0[0] + (rc[0] - i0[0]) * u, i0[1] + (rc[1] + 10.0 - i0[1]) * u) for u in np.linspace(0, 1, 30)], Z + 0.2, Z + 3.4, Z + 4.4, 5.0)
    ring_deck(rc[0], rc[1], Z + 3.4, R=13.0, r=8.5)
flush('walk_', bc)
print('bridge, ramp, M37, walkway built')
