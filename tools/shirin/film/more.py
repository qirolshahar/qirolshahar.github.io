# what makes the quarters lived in (run inside gen.py, twice: PART 'ground' before the ground is laid, PART 'things' after trees and lamps):
# a pavement and street lamps along the ring, beds with clipped hedges and bushes at the houses' feet, playgrounds, ball courts, parked cars in the lanes.
# Has its own dice, so that nothing that stood before moves.
if PART == 'ground':
    R3 = random.Random(158); MORE_TH = []; MORE_SP = []; MORE_BUSH = []; MORE_LAMP = []; MORE_HEDGE = []; MORE_WALK = []; KIT = []
    loopL = LineString(RD['loop'] + RD['loop'][:1]); hard0 = unary_union([road.buffer(.3), water.buffer(1.), built.buffer(.9), ofoot.buffer(1.)])
    ringpave = loopL.buffer(17.0).difference(loopL.buffer(14.3)).difference(hard0).intersection(land).difference(box(-700, -50, 540, 1300))
    ringpave = unary_union([p for p in polys(ringpave) if p.area > 60])
    # yards: what is between the houses' rows
    rubber = []; blobs = []; court = []; courtb = []; marks = []; lanes_ = [x for x in (683, 819, 955, 1091, 1227, 1363, 1499)]
    def free_in(x0, y0, x1, y1): b = box(x0, y0, x1, y1); return not b.intersects(unary_union([built.buffer(1.5), water.buffer(1.5), ofoot.buffer(1.5), road, corr]))
    for i, g in enumerate(yards):
        x0, y0, x1, y1 = g.bounds; cx = (x0 + x1) / 2; n_ = 0
        for sd in (-1, 1):
            hw = (x1 - x0) / 2 - 31.5; mx = cx + sd * (2.6 + hw / 2)
            if hw < 12: continue
            yy = [(y0 + y1) / 2] if y1 - y0 < 125 else [(y0 + y1) / 2 - 20, (y0 + y1) / 2 + 20]
            for my in yy:
                play = (i + (sd > 0) + n_) % 2 == 0; n_ += 1
                if play:
                    w_, d_ = min(hw - 2, 17), 13.
                    if not free_in(mx - w_ / 2, my - d_ / 2, mx + w_ / 2, my + d_ / 2): continue
                    rubber.append(sup(mx, my, w_ / 2, d_ / 2, 3.2, 32)); [blobs.append(ell(mx + R3.uniform(-.3, .3) * w_, my + R3.uniform(-.28, .28) * d_, *(lambda q: (q, q))(R3.uniform(1.3, 2.3)), 20)) for _ in range(3)]
                    KIT.append(('play', mx, my, w_, d_)); [MORE_TH.append(('be', mx + e * w_ * .3, my + sg * (d_ / 2 + 1.1), 0, -sg, 1.)) for e in (-1, 1) for sg in (-1, 1)]; MORE_TH.append(('bw', mx, my - d_ / 2 - 1.1, 0, 1, .8))
                    MORE_LAMP += [(mx - w_ / 2 - 1.2, my - d_ / 2 - 1.2), (mx + w_ / 2 + 1.2, my + d_ / 2 + 1.2)]
                else:
                    w_, d_ = (15., 27.) if hw > 17 and y1 - y0 > 100 else (13., 20.)
                    if w_ + 1 > hw or not free_in(mx - w_ / 2, my - d_ / 2, mx + w_ / 2, my + d_ / 2): continue
                    court.append(box(mx - w_ / 2 + 1.3, my - d_ / 2 + 1.3, mx + w_ / 2 - 1.3, my + d_ / 2 - 1.3)); courtb.append(box(mx - w_ / 2, my - d_ / 2, mx + w_ / 2, my + d_ / 2)); KIT.append(('court', mx, my, w_, d_))
                    a_, b_ = w_ / 2 - 1.3, d_ / 2 - 1.3; L_ = lambda p: LineString(p).buffer(.035, cap_style=2, join_style=2)
                    marks += [L_([(mx - a_, my - b_), (mx + a_, my - b_), (mx + a_, my + b_), (mx - a_, my + b_), (mx - a_, my - b_)]), L_([(mx - a_, my), (mx + a_, my)]), L_(ell(mx, my, 1.8, 1.8, 28).exterior.coords)]
                    for sg in (-1, 1): marks += [L_([(mx - 1.8, my + sg * b_), (mx - 1.8, my + sg * (b_ - 4.6)), (mx + 1.8, my + sg * (b_ - 4.6)), (mx + 1.8, my + sg * b_)]), L_([(mx + 4.8 * math.cos(t), my + sg * (b_ - 1.2 - 4.8 * math.sin(t))) for t in np.linspace(.05, math.pi - .05, 20)])]
    rubber = unary_union(rubber).difference(unary_union(built)); court = unary_union(court); courtb = unary_union(courtb).difference(court); blobs = unary_union(blobs).intersection(rubber); rubber = rubber.difference(blobs); marks = unary_union(marks)
    # beds at the houses' feet: soil and bark, a clipped hedge on its outer edge or loose bushes; not before the doors
    open_ = unary_union([p1, g2, road.buffer(.6), corr, water.buffer(.5), rubber.buffer(.5), courtb.buffer(.5), court, ofoot.buffer(1.)]); shapely.prepare(open_); beds = []
    for p in BLK:
        q = np.array(shapely.geometry.polygon.orient(p).exterior.coords)
        if len(q) != 5 or p.area > 900: continue
        for i in range(4):
            A, B = q[i], q[i + 1]; L = np.hypot(*(B - A)); t = (B - A) / L; m = np.array([t[1], -t[0]]); dr = L * (.5 if i % 2 == 0 else .3) if L > 14 else -9.
            for a_, b_ in ((1.0, min(dr - 3.2, L - 1.) if dr > 0 else L - 1.), (dr + 3.2, L - 1.)) if dr > 0 else ((1.0, L - 1.),):
                if b_ - a_ < 2.5: continue
                s_ = Polygon([A + t * a_ + m * .05, A + t * b_ + m * .05, A + t * b_ + m * 2.0, A + t * a_ + m * 2.0])
                if open_.intersects(s_): s_ = s_.difference(open_.buffer(.15)); s_ = max(polys(s_), key=lambda z: z.area, default=Polygon())
                if s_.area < 3.5 or not land.contains(s_): continue
                beds.append(s_); way_ = R3.random(); d_ = a_ + .8
                if way_ < .42: h_ = LineString([A + t * (a_ + .3) + m * 1.6, A + t * (b_ - .3) + m * 1.6]).intersection(s_.buffer(-.25)); MORE_HEDGE += [z for z in (h_.geoms if hasattr(h_, 'geoms') else [h_]) if z.length > 1.5]
                if way_ < .88:
                    while d_ < b_ - .6:
                        c = A + t * d_ + m * R3.uniform(.75, 1.0) if way_ < .42 else A + t * d_ + m * R3.uniform(.9, 1.3)
                        if s_.buffer(-.3).contains(Point(c)) and R3.random() < .8: MORE_BUSH.append((*c, R3.uniform(.55, .95)))
                        d_ += R3.uniform(1.5, 3.4)
    beds = unary_union(beds)
    new_ = unary_union([ringpave, rubber, blobs, court, courtb, beds]); g0 = g0.difference(new_); s7 = s7.difference(new_); ringpave = ringpave.difference(unary_union([p1, g2, beds, s6]))
    MORE_G = [(2, ringpave, .14), (14, rubber, .15), (10, blobs, .15), (13, court, .15), (14, courtb, .15), (15, beds, .16), (4, marks, .158)]
else:
    # trees that stood where something is now make way
    tk = unary_union([ringpave.buffer(.5), rubber.buffer(1.5), blobs.buffer(1.), court.buffer(1.5), courtb.buffer(1.2), beds.buffer(.1)]); shapely.prepare(tk); n0 = len(TREES)
    TREES[:] = [q for q in TREES if not tk.contains(Point(q[0], q[1]))]; print('trees that made way', n0 - len(TREES))
    for u, v, z_, k_, s in ROOFT: tree(u, v, k_, s * (2. if k_ == 15 else 1.), 0., z_)
    for u, v, s in MORE_BUSH: tree(u, v, 15, s, 0. if R3.random() > .10 else 1., H0)
    for L_ in MORE_HEDGE:
        for q in polys(L_.buffer(.38, cap_style=2)): block(q, H0 + .1, H0 + .1 + .72, 17, (1, 1, 1), roof=17, name='mid', solid=True, seed=.5, cu=40)
    TP = [(q[0], q[1]) for q in TREES if q[3] != 15]; from scipy.spatial import cKDTree; KT = cKDTree(TP)
    def post(u, v, h=4.6):
        if KT.query((u, v))[0] > 1.3 and not built.buffer(.5).contains(Point(u, v)) and not unary_union([p1, g2]).contains(Point(u, v)): lamp(u, v, h); SOLID.append((Point(u, v).buffer(.12, 2), H0, H0 + h))
    for u, v in MORE_LAMP: post(u, v)
    # the ring's lamps lean over the road from behind the kerb
    def streetlamp(c, m, h=9.2):
        p = (*c, H0); stick('near', p, (*c, H0 + h), .10, 0, (.60, .61, .63), 6, .055); stick('near', p, (*c, H0 + .7), .16, 0, (.55, .56, .58), 6, .14)
        e = c + m * 2.1; stick('near', (*c, H0 + h - .05), (*e, H0 + h + .32), .045, 0, (.60, .61, .63), 5); a = np.array([-m[1], m[0]])
        plate(Polygon([e - a * .17 - m * .45, e + a * .17 - m * .45, e + a * .17 + m * .45, e - a * .17 + m * .45]), H0 + h + .26, H0 + h + .38, 14, (.5, .51, .53), smooth=False); plate(Polygon([e - a * .13 - m * .38, e + a * .13 - m * .38, e + a * .13 + m * .38, e - a * .13 + m * .38]), H0 + h + .23, H0 + h + .262, 25, (1, 1, 1), smooth=False); LAMPS.append((*e, h + .2)); SOLID.append((Point(c).buffer(.16, 2), H0, H0 + h))
    Lc = LineString(loopL.coords); n_ = 0; mouth = unary_union([road.buffer(3.), LineString(RD['spur']).buffer(11.)])
    for sd in (-1, 1):
        d_ = 8. if sd < 0 else 25.
        while d_ < Lc.length:
            a, b = (np.array(Lc.interpolate(d_ + e).coords[0]) for e in (-.5, .5)); t = b - a; t /= np.hypot(*t); m = np.array([-t[1], t[0]]) * sd; c = (a + b) / 2 + m * 9.6
            for e in (0, 2.2, -2.2, 4., -4.):
                q = c + t * e
                if KT.query(q)[0] > 1.1 and not mouth.contains(Point(q)) and not unary_union([p1, g2]).contains(Point(q)): streetlamp(q, -m); n_ += 1; break
            d_ += 34.
    print('lamps on the ring', n_)
    for sd in (-1, 1):                                                      # seats, bins and stops along its pavement
        d_ = 30.
        while d_ < Lc.length - 20:
            a, b = (np.array(Lc.interpolate(d_ + e).coords[0]) for e in (-.5, .5)); t = b - a; t /= np.hypot(*t); m = np.array([-t[1], t[0]]) * sd; c = (a + b) / 2 + m * 13.5
            if not mouth.buffer(3).contains(Point(c)) and KT.query(c)[0] > 1.5 and ringpave.buffer(1.5).contains(Point(c)): MORE_TH.append(('be', *c, *m, 1.)); MORE_TH.append(('bw', *(c + t * 2.), *m, .8)) if R3.random() < .5 else None
            d_ += R3.uniform(38, 60)
    for u, v, dv in ((760, 392.2, 1), (1160, 392.2, 1), (1460, 392.2, 1), (720, 413.8, -1), (1100, 413.8, -1), (1400, 413.8, -1), (900, 699.8, -1), (1300, 699.8, -1), (1020, 678.2, 1)):
        if not mouth.contains(Point(u, v)): TREES[:] = [q for q in TREES if (q[0] - u) ** 2 + (q[1] - v) ** 2 > 16.]; MORE_TH.append(('st', u, v, 0, dv, 1.))
    for x in lanes_:                                                       # cars stand on both sides of the lanes between the quarters
        for y in np.r_[np.arange(424, 532, 6.4), np.arange(560, 668, 6.4)]:
            for s_, k in ((-1, .55), (1, .5)):
                if R3.random() < k: MORE_SP.append((x + s_ * 2.95, y, 0, -s_))
    # playgrounds: a tower with a roof and a slide, swings, a seesaw, a climbing arch; courts: a fence of posts and rails, two baskets
    COL = [(.80, .12, .08), (.95, .55, .05), (.06, .30, .62), (.10, .45, .20), (.90, .74, .10)]
    def st(a, b, r, c, n=6): stick('near', a, b, r, 14, c, n)
    for kind_, mx, my, w_, d_ in KIT:
        z = H0 + .15; c1, c2, c3 = R3.sample(COL, 3)
        if kind_ == 'court':
            fx, fy = w_ / 2 - .1, d_ / 2 - .1; P_ = [(-fx, -fy), (fx, -fy), (fx, fy), (-fx, fy)]
            for i in range(4):
                A, B = np.array(P_[i]), np.array(P_[(i + 1) % 4]); L = np.hypot(*(B - A)); n = int(round(L / 2.6))
                for j in range(n):
                    q = A + (B - A) * j / n; st((mx + q[0], my + q[1], z), (mx + q[0], my + q[1], z + 3.), .035, (.16, .30, .22))
                if i == 1: A2 = A + (B - A) * .40; B2 = A + (B - A) * .60; segs = ((A, A2), (B2, B))                    # the way in
                else: segs = ((A, B),)
                for a_, b_ in segs:
                    for h_ in (.08, .55, 1.05, 1.55, 2.05, 2.5, 2.98): st((mx + a_[0], my + a_[1], z + h_), (mx + b_[0], my + b_[1], z + h_), .018 if 0.1 < h_ < 2.9 else .03, (.16, .30, .22), 4)
                    SOLID.append((LineString([(mx + a_[0], my + a_[1]), (mx + b_[0], my + b_[1])]).buffer(.05, cap_style=2), z - .1, z + 3.))
            for sg in (-1, 1):
                y_ = my + sg * (d_ / 2 - .75); st((mx, y_, z), (mx, y_, z + 3.3), .07, (.5, .52, .55)); st((mx, y_, z + 3.25), (mx, y_ - sg * 1.0, z + 3.35), .05, (.5, .52, .55))
                bb = Polygon([(mx - .9, y_ - sg * 1.0), (mx + .9, y_ - sg * 1.0), (mx + .9, y_ - sg * 1.04), (mx - .9, y_ - sg * 1.04)]); plate(bb, z + 2.9, z + 3.95, 0, (1.5, 1.5, 1.5), smooth=False); SOLID.append((Point(mx, y_).buffer(.1, 2), z - .1, z + 3.4))
                t_ = np.linspace(0, 2 * math.pi, 9); [st((mx + .23 * math.cos(t_[j]), y_ - sg * 1.3 + .23 * math.sin(t_[j]), z + 3.05), (mx + .23 * math.cos(t_[j + 1]), y_ - sg * 1.3 + .23 * math.sin(t_[j + 1]), z + 3.05), .012, (.85, .25, .05), 4) for j in range(8)]
            continue
        ox, oy = mx - w_ * .24, my + d_ * .1                              # the tower
        for dx, dy in ((-.7, -.7), (.7, -.7), (.7, .7), (-.7, .7)): st((ox + dx, oy + dy, z), (ox + dx, oy + dy, z + 2.9), .05, c1)
        plate(box(ox - .75, oy - .75, ox + .75, oy + .75), z + 1.3, z + 1.38, 14, (.45, .33, .20), smooth=False)
        for h_ in (1.75, 2.1): [st((ox + a_[0], oy + a_[1], z + h_), (ox + b_[0], oy + b_[1], z + h_), .025, c2, 4) for a_, b_ in (((-.7, .7), (.7, .7)), ((-.7, -.7), (-.7, .7)))]
        apex = (ox, oy, z + 3.75); C_ = [(ox - .95, oy - .95, z + 2.85), (ox + .95, oy - .95, z + 2.85), (ox + .95, oy + .95, z + 2.85), (ox - .95, oy + .95, z + 2.85)]
        for j in range(4):
            a_, b_ = np.array(C_[j]), np.array(C_[(j + 1) % 4]); nn_ = np.cross(b_ - a_, np.array(apex) - a_); nn_ /= np.linalg.norm(nn_); put('near', [a_, b_, apex, a_, b_, apex], np.r_[np.tile(nn_, (3, 1)), np.tile(-nn_, (3, 1))], [(0, 0), (1, 0), (.5, 1)] * 2, 14, [(0, 2, 1), (3, 4, 5)], c3, .3)
        sl = np.linspace(0, 1, 9); sec = [[(ox + .75 + 2.6 * q + .0, oy - .36, z + max(1.36 - 1.5 * q + .22 * q * q * q, .12) + .24), (ox + .75 + 2.6 * q, oy - .30, z + max(1.36 - 1.5 * q + .22 * q ** 3, .12)), (ox + .75 + 2.6 * q, oy + .30, z + max(1.36 - 1.5 * q + .22 * q ** 3, .12)), (ox + .75 + 2.6 * q, oy + .36, z + max(1.36 - 1.5 * q + .22 * q ** 3, .12) + .24)] for q in sl]
        loft('near', sec, 14, c2, .3, closed=False); loft('near', sec, 14, c2, .3, closed=False, flip=True)
        for h_ in np.arange(.25, 1.3, .26): st((ox - .30, oy - .9 - .35 * (1.3 - h_), z + h_), (ox + .30, oy - .9 - .35 * (1.3 - h_), z + h_), .02, c3, 4)
        for e in (-.30, .30): st((ox + e, oy - 1.3, z), (ox + e, oy - .72, z + 1.9), .025, c3, 5)
        SOLID.append((box(ox - .8, oy - .8, ox + .8, oy + .8), z - .1, z + 1.35)); SOLID.append((box(ox + .8, oy - .36, ox + 2.4, oy + .36), z - .1, z + .6))
        sx_, sy_ = mx + w_ * .26, my + d_ * .2                           # swings
        for e in (-1.7, 1.7): st((sx_ + e, sy_ - .9, z), (sx_ + e, sy_, z + 2.25), .045, c2), st((sx_ + e, sy_ + .9, z), (sx_ + e, sy_, z + 2.25), .045, c2); SOLID.append((box(sx_ + e - .08, sy_ - .9, sx_ + e + .08, sy_ + .9), z - .1, z + 1.6))
        st((sx_ - 1.7, sy_, z + 2.25), (sx_ + 1.7, sy_, z + 2.25), .05, c2)
        for e in (-.8, .8):
            sw = R3.uniform(-.25, .25); [st((sx_ + e + q, sy_, z + 2.25), (sx_ + e + q, sy_ + sw, z + .5), .008, (.5, .5, .52), 4) for q in (-.22, .22)]; plate(box(sx_ + e - .24, sy_ + sw - .11, sx_ + e + .24, sy_ + sw + .11), z + .47, z + .51, 14, c1, smooth=False)
        qx, qy = mx + w_ * .18, my - d_ * .24; st((qx, qy, z), (qx, qy, z + .5), .09, (.4, .42, .45)); st((qx - 1.4, qy, z + .32), (qx + 1.4, qy, z + .74), .05, c3)          # a seesaw
        [st((qx + e * 1.1, qy, z + .53 + e * .165), (qx + e * 1.1, qy, z + .9 + e * .165), .018, c1, 4) for e in (-1, 1)]; SOLID.append((box(qx - 1.3, qy - .06, qx + 1.3, qy + .06), z - .1, z + .6))
        ax, ay = mx - w_ * .22, my - d_ * .30; T_ = np.linspace(0, math.pi, 9)                                                                                      # a climbing arch
        for e in (-.45, .45): [st((ax + 1.3 * math.cos(T_[j]), ay + e, z + 1.5 * math.sin(T_[j])), (ax + 1.3 * math.cos(T_[j + 1]), ay + e, z + 1.5 * math.sin(T_[j + 1])), .03, c1, 5) for j in range(8)]
        for j in range(1, 8): st((ax + 1.3 * math.cos(T_[j]), ay - .45, z + 1.5 * math.sin(T_[j])), (ax + 1.3 * math.cos(T_[j]), ay + .45, z + 1.5 * math.sin(T_[j])), .022, c2, 4)
        SOLID.append((box(ax - 1.3, ay - .48, ax + 1.3, ay + .48), z - .1, z + .8))
        for e in (-1, 1): bx, by = mx + e * w_ * .06, my + d_ * .34; st((bx, by, z), (bx, by, z + .4), .05, (.5, .5, .52)); st((bx - .3, by, z + .55), (bx + .3, by, z + .55), .16, c2 if e > 0 else c3, 7)   # spring riders
    # people use the ring's pavement too
    for g in polys(ringpave):
        pass
    for sd in (-1, 1):
        run = []
        for d_ in np.arange(0, Lc.length, 4.):
            a, b = (np.array(Lc.interpolate((d_ + e) % Lc.length).coords[0]) for e in (-.5, .5)); t = b - a; t /= np.hypot(*t); c = (a + b) / 2 + np.array([-t[1], t[0]]) * sd * 15.65
            if ringpave.buffer(.2).contains(Point(c)): run.append(tuple(c))
            else:
                if len(run) > 10: path(run, 2)
                run = []
        if len(run) > 10: path(run, 2)
    print('more: beds', round(beds.area), 'bushes', len(MORE_BUSH), 'hedges', len(MORE_HEDGE), 'kit', len(KIT), 'cars', len(MORE_SP))
