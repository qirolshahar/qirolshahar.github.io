# the plan itself (run inside gen.py)
GATE = []                                                      # archways: a street goes through the building
BLK = []                                                       # building plots: no trees there
def plot(g): BLK.append(g); return g
XC = 900.
# ---------------- water: river side, lagoon, island
def bank(u): return float(np.interp(u, [-560, -420, -300, -50, 420, 560, 700, 950, 1200, 1450, 1700], [95, 80, 38, 0, 0, 2, 4, 14, 56, 110, 156]))
ish = Polygon([(u, bank(u) + 7) for u in range(-440, 441, 20)] + [(u, 20 + 178 * (1 - (abs(u) / 452) ** 2.1) + 10 * math.sin(u * .021)) for u in range(440, -441, -20)]).buffer(0).buffer(-8).buffer(8)
lag0 = Polygon([(u, bank(u) + 9) for u in range(-540, 541, 20)] + [(u, max(bank(u) + 22, 322 * (1 - (abs(u) / 640) ** 2.6) - 14 * math.exp(-(u / 90.) ** 2) * -1 + 6 * math.sin(u * .017 + 1))) for u in range(540, -541, -20)]).buffer(0)
isl = ish; lagoon = lag0.difference(isl.buffer(1.0))
# ---------------- streets
avA = box(-560, 384, 640, 422); avM = box(-560, 664, 640, 744); avN = box(-560, 1050, 640, 1071); avX = box(-560, 1206, 640, 1224)
cross = [box(x - w / 2, 384, x + w / 2, 1224) for x, w in ((-352, 20), (352, 20), (-548, 14))] + [box(519, 700, 534, 1224)]
road = unary_union([avA, avM, avN, avX] + cross).buffer(9).buffer(-9)
RD = json.load(open(sys.argv[1] + '/roads_uv.json')); corr = unary_union([LineString(RD['loop'] + RD['loop'][:1]).buffer(8.0), LineString(RD['spur']).buffer(7.5, cap_style=2)])   # streets the game draws itself
road = road.difference(corr).intersection(box(-560, 300, 534, 1300))
EAST = unary_union([box(534, 338, 1705, 800), Polygon([(u, bank(u) + 12) for u in range(540, 1706, 25)] + [(1705, 340), (540, 340)])])
med = [box(a, 401.4, b, 404.6) for a, b in ((-532, -380), (-324, -9), (9, 324), (380, 470))] + [box(a, 692, b, 716) for a, b in ((-532, -380), (-324, -9), (9, 324), (380, 470))]
med += [box(a, y0, b, y1) for a, b in ((-532, -380), (-324, -9), (9, 324), (380, 470)) for y0, y1 in ((674, 677), (731, 734))]
med = [m.buffer(-1.4).buffer(1.4) for m in med]; road = road.difference(unary_union(med))
site = box(-600, -10, 640, 1250); land = unary_union([box(-560, 100, 534, 1224), lag0.buffer(26)]).intersection(box(-600, -5, 640, 1300))
land = unary_union([land, EAST, Polygon([(u, bank(u) + 2) for u in range(-560, 561, 20)] + [(560, 330), (-560, 330)])]).difference(corr)
# ---------------- parks: the promenade, ponds, the orange walk
prom = cat([(0, 326), (5, 350), (-3, 384)], 6); promA = way([(0, 322), (4, 352), (0, 386)], 13)
promN = way([(0, 421), (7, 470), (-7, 530), (7, 595), (0, 664)], 15); promI = way([(0, 421), (-6, 470), (6, 530), (-6, 595), (0, 664)], 34)
R0 = (0, 902); rpark = sup(0, 897, 332, 140, 3.2, 72); ringP = ell(*R0, 74, 62).difference(ell(*R0, 63, 51)); disc = ell(*R0, 51, 40)
def rb(a, dx, w): return way([(R0[0] + dx + 26 * math.cos(t) * a, R0[1] + 34 * math.sin(t)) for t in np.linspace(-1.5, 1.5, 7)], w, 8)
def ess(dx, dy, sc, w):                                          # the project's mark: an S of flowing lines
    p = [(-24, -14), (-10, -25), (12, -23), (19, -9), (5, 0), (-11, 7), (-17, 18), (-2, 27), (17, 22)]; return way([(R0[0] + dx + x * sc, R0[1] + dy + y * sc) for x, y in p], w, 8)
essp = Polygon()
essA = unary_union([ess(0, 0, 1.22, 11.5), ess(-9, 6, .74, 2.4), ess(10, -7, .74, 2.4)]).intersection(disc.buffer(-3)); essB = unary_union([ess(-1.4, .8, 1.22, 4.2), ess(3.4, -2., 1.2, 1.5)]).intersection(essA.buffer(-.5)); essR = ell(*R0, 48, 37).difference(ell(*R0, 44.5, 33.8))
ponds = [ell(-62, 470, 22, 12, rot=.7), ell(64, 505, 26, 11, rot=-.6), ell(-58, 585, 24, 13, rot=-.5), ell(60, 610, 20, 12, rot=.5), ell(-165, 850, 34, 17, rot=.4), ell(-150, 950, 26, 20), ell(150, 860, 30, 15, rot=-.5), ell(168, 955, 36, 16, rot=.35), ell(-255, 900, 22, 13, rot=1.2), ell(255, 905, 24, 13, rot=-1.1), ell(640, 120, 34, 17, rot=.3), ell(800, 250, 30, 14, rot=-.4), ell(1010, 160, 36, 16, rot=.3), ell(1210, 200, 34, 15, rot=.4), ell(1420, 230, 32, 14, rot=.2), ell(1600, 260, 28, 13, rot=.3)]
WAYS = [(p, w) for p, w in (([(-96, 440), (-40, 500), (0, 540), (52, 565), (96, 640)], 5), ([(96, 440), (40, 488), (0, 520), (-50, 560), (-96, 640)], 5), ([(-90, 432), (-84, 520), (-90, 655)], 4), ([(90, 432), (84, 520), (90, 655)], 4),
    ([(0, 744), (0, 800), (0, 842)], 16), ([(0, 962), (0, 1010), (0, 1052)], 16), ([(-72, 902), (-190, 905), (-338, 880)], 6), ([(72, 902), (190, 905), (338, 880)], 6), ([(-50, 858), (-130, 800), (-300, 772)], 5), ([(50, 858), (130, 800), (300, 772)], 5),
    ([(-50, 948), (-120, 1005), (-300, 1030)], 5), ([(50, 948), (120, 1005), (300, 1030)], 5), ([(-215, 790), (-205, 900), (-225, 1020)], 5), ([(215, 790), (205, 900), (225, 1020)], 5), ([(-110, 780), (-105, 850), (-120, 930), (-100, 1030)], 4), ([(110, 780), (105, 850), (120, 930), (100, 1030)], 4),
    ([(-440, 352), (-200, 338), (0, 342), (200, 338), (440, 352)], 6), ([(-400, 372), (0, 374), (400, 372)], 4))]
paths = [way(p, w) for p, w in WAYS]
ISW = [(p, w) for p, w in (([(-390, 78), (-250, 90), (-120, 70), (0, 92), (130, 70), (260, 88), (380, 62)], 7), ([(-340, 66), (-200, 50), (0, 30), (200, 34), (350, 40)], 5), ([(-300, 110), (-170, 140), (-60, 160), (60, 160), (180, 138), (300, 104)], 5),
    ([(-200, 50), (-190, 95), (-170, 140)], 4), ([(200, 34), (190, 90), (180, 138)], 4), ([(-90, 40), (-100, 110), (-60, 160)], 4), ([(95, 40), (105, 110), (60, 160)], 4), ([(-290, 58), (-280, 108)], 4), ([(290, 38), (285, 105)], 4))]
isp = [way(p, w) for p, w in ISW]; WAYS = WAYS + ISW
ipond = [ell(-42, 66, 40, 21, rot=.25), ell(70, 56, 34, 15, rot=.1), ell(-140, 108, 28, 13, rot=.5), ell(150, 104, 26, 12, rot=-.4), ell(-240, 78, 30, 12, rot=.2), ell(245, 64, 26, 11, rot=-.2)]
pools = [ell(-46, 64, 24, 12, rot=.25), ell(74, 57, 20, 9)]
def lob(cx, cy, a, b, n=5, amp=.12, rot=0., m=72):
    t = np.linspace(0, 2 * math.pi, m, endpoint=False); k = 1 + amp * np.cos(n * t); x, y = a * k * np.cos(t), b * k * np.sin(t); c, s_ = math.cos(rot), math.sin(rot); return Polygon(np.c_[cx + x * c - y * s_, cy + x * s_ + y * c])
ARENA = (30, 124); dome = lob(*ARENA, 25.5, 20.5, 5, .06); WHEEL = (-215., 54., 30.); plaza = [lob(*ARENA, 34, 27, 5, .05), ell(WHEEL[0], WHEEL[1], 15, 9), ell(-22, 352, 24, 14, rot=.3), ell(-225, 110, 20, 14), ell(228, 98, 18, 13), ell(-335, 86, 14, 9), ell(340, 60, 14, 8), ell(0, 90, 26, 14), ell(-250, 830, 22, 15), ell(250, 980, 22, 15), ell(-110, 990, 16, 12), ell(110, 815, 16, 12)]
beach = [ell(-120, 172, 30, 9, rot=.1), ell(120, 170, 30, 9, rot=-.1)]
orange = [([(-92, 60, 0), (-60, 95, 1.2), (-22, 130, 4.5), (-6, 170, 6.4), (2, 210, 7), (6, 262, 7), (0, 320, 6.6), (-4, 384, 6.6), (4, 424, 6.4), (30, 455, 4.6), (44, 490, 3), (24, 530, 2), (-30, 552, 1.6), (-66, 545, 1), (-84, 515, .5), (-60, 492, .25), (-20, 500, .2)], 8.4),
    ([(-6, 176, 6.4), (30, 172, 6), (74, 160, 3.6), (104, 140, .9), (118, 122, .1)], 6.), ([(1, 200, 7), (-20, 201, 7), (-42, 208, 7), (-57, 222, 7)], 5.6), ([(3, 204, 7), (24, 205, 7), (46, 212, 7), (61, 226, 7)], 5.6),
    ([(24, 530, 2), (52, 556, 1.6), (72, 590, 2.6), (56, 632, 5), (40, 664, 6.4), (36, 704, 6.6), (44, 744, 6.4), (80, 775, 4.4), (128, 800, 2.4), (178, 815, 1), (214, 850, .5), (205, 895, .3), (160, 905, .3), (132, 880, .3), (140, 838, .5), (178, 815, 1)], 6.),
    ([(-36, 704, 6.6), (-48, 748, 6.2), (-86, 776, 4), (-130, 798, 2), (-190, 806, .8), (-226, 842, .4), (-222, 890, .3), (-176, 905, .3), (-150, 936, .3), (-182, 980, .3), (-236, 975, .3), (-250, 930, .3), (-222, 890, .3)], 6.)]
ofoot = unary_union([way([p[:2] for p in w], b) for w, b in orange])
OV = [(-64, 236, .5), (68, 240, -.5)]; deckr = [ell(x, y, 19, 13.5, 56, q).difference(ell(x, y, 14.2, 9.2, 56, q)) for x, y, q in OV]
# ---------------- names, doors, things on roofs
BOARDS = 32
def board(a, b, h0, h1, k=None):                                          # a name over a shop: a picture of names, one of 32
    a, b = np.array(a, float), np.array(b, float); t = (b - a) / np.hypot(*(b - a)); m = np.array([t[1], -t[0]]); k = R.randrange(BOARDS) if k is None else k
    put('mid', [(*a, h0), (*b, h0), (*b, h1), (*a, h1)], (*m, 0), [(0, 0), (1, 0), (1, 1), (0, 1)], 20, [(0, 2, 1), (0, 3, 2)], WH, (k + .5) / BOARDS)
def door(c, t, m, w=3.4, h=3.1, out=1.35):                                # a way in: a glass porch with a roof, a step before it
    c = np.array(c); q = lambda w_, o0, o1: Polygon([c - t * w_ / 2 + m * o0, c - t * w_ / 2 + m * o1, c + t * w_ / 2 + m * o1, c + t * w_ / 2 + m * o0]).buffer(0)
    block(q(w, -.1, out), H0 + .14, H0 + h, 4, (.8, .8, .8), roof=None, name='mid', solid=False, seed=.31, smooth=False, cu=30); plate(q(w + 1.5, -.1, out + 1.3), H0 + h, H0 + h + .26, 0, name='mid', smooth=False); plate(q(w + 1., -.1, out + 1.6), H0 + .1, H0 + .27, 12, (1.05, 1.03, 1.), name='mid', smooth=False, under=False)
    for sd in (-1, 1): p_ = c + t * sd * (w / 2 + .45) + m * (out + .95); stick('mid', (*p_, H0), (*p_, H0 + h), .08, 14, (.5, .5, .52), 6)
def units(p, z, n=3):                                                     # what stands on a roof: cooling, vents
    a = p.bounds
    for i in range(n): x, y = R.uniform(a[0] + 2, a[2] - 2), R.uniform(a[1] + 2, a[3] - 2); w_ = R.uniform(.9, 2.2); [block(rect(x, y, w_, R.uniform(.8, 1.4)), z, z + R.uniform(.8, 1.5), 14, (1.05, 1.05, 1.05), roof=14, name='mid', solid=False, smooth=False, rt=(.8, .8, .8))] if p.contains(Point(x, y).buffer(1.6)) else None
# ---------------- white podiums and glass round the axis park (both sides alike, a little turned)
def tower_round(cx, cy, a, b, fl0, n, pod_h, tint=(1, 1, 1), crown=True):
    p = ell(cx, cy, a, b, 40); h1 = pod_h + n * 3.9; plot(p); block(p, H0 + pod_h, H0 + h1, 16, tint, seed=R.random()); bands(p, H0 + pod_h, H0 + h1, 3.9, .55, .22); fins(p, H0 + pod_h + 27.3, H0 + h1 - .6, 3.0, .62, .10, (.62, .72, .84))
    top = p.buffer(-3.2); block(top, H0 + h1, H0 + h1 + 4.6, 1)
    if crown:
        plate(p.buffer(1.7).difference(p.buffer(-.1)), H0 + h1 + 5.6, H0 + h1 + 6.5, 0, (.86, .87, .88), name='mid')
        for i in range(10): t = i * math.pi / 5; stick('near', (cx + a * .97 * math.cos(t), cy + b * .97 * math.sin(t), H0 + h1), (cx + a * .97 * math.cos(t), cy + b * .97 * math.sin(t), H0 + h1 + 5.5), .22)
def terraces(g, n, pod_h, step=3, back=3.6, hole=None, fl=3.7):
    """floors that draw back every few storeys, white edges, glass between"""
    h = H0 + pod_h; q = g; left = n
    while left > 0 and polys(q):
        m = min(step, left); block(q, h, h + m * fl, 1); bands(polys(q)[0], h, h + m * fl, fl, 1.5, .5); h += m * fl; left -= m; q = AF.translate(q.buffer(-back), 0, 1.2).buffer(-1).buffer(1)
    if polys(q): block(q.buffer(-2), h, h + 3.2, 0)
def podium(g, fl=2, holes=(), gates=()):
    """gates: where a street goes through it: an archway 7.6 m high, the upper floor goes on above"""
    h = H0 + 5.2 * fl; q = g.difference(unary_union(list(holes))) if holes else g; plot(g); whole = q; after = None
    if gates:
        st = R.getstate(); R.random(); o_ = LineString(polys(q)[0].buffer(1.34).exterior.coords); e_ = R.uniform(4, 14)
        while e_ < o_.length - 8: e_ += R.uniform(17, 34)
        after = R.getstate(); R.setstate(st)                                        # (the rest of the quarter stays as it was)
        u_ = unary_union(list(gates)); GATE.append(u_); span = q.intersection(u_); q = q.difference(u_); gh = H0 + 7.6
        block(span, gh, h, 9, parapet=1.0); flat('mass', span, gh, 0, up=False)
        for p in polys(span): plate(p.buffer(.7, join_style=2).difference(p.buffer(-.05)), gh - .35, gh + .45, 0, name='mid')
    block(q, H0, h, 9, parapet=1.0)
    for i in range(1, fl + 1):
        for p in (polys(q) if i < fl else [polys(whole)[0]]): plate(p.buffer(1.3).difference(p.buffer(-.05)), h - 5.2 * (fl - i) - .8, h - 5.2 * (fl - i) + (.9 if i == fl else 0), 0, name='mid')
    for p in (polys(q) if gates else polys(q)[:1]):
        o_ = LineString(p.buffer(1.34).exterior.coords); o_ = o_ if shapely.is_ccw(o_) else o_.reverse(); e_ = R.uniform(4, 14)
        while e_ < o_.length - 8:
            a_, b_ = np.array(o_.interpolate(e_).coords[0]), np.array(o_.interpolate(e_ + 5.2).coords[0]); n_ = np.array([(b_ - a_)[1], -(b_ - a_)[0]]) / np.hypot(*(b_ - a_)); board(a_ + n_ * .25, b_ + n_ * .25, H0 + 4.36, H0 + 5.24); e_ += R.uniform(17, 34)
    return 5.2 * fl
for sx in (-1, 1):
    g = sup(sx * 158, 462, 52, 31, 3.4, 44); hp = podium(g, 2, [ell(sx * 188, 470, 11, 9)]); tower_round(sx * 145, 458, 20, 18, 0, 15 + (sx > 0), hp)
    g2 = sup(sx * 168, 545, 46, 30, 3., 44, rot=sx * .12); hp = podium(g2, 2, [ell(sx * 186, 552, 8, 11)]); terraces(sup(sx * 150, 540, 19, 22, 2.6, 36, sx * .2), 9, hp); terraces(sup(sx * 192, 535, 13, 17, 3, 32), 5, hp, 2, 2.2)
    g3 = sup(sx * 160, 622, 50, 28, 3.4, 44, rot=-sx * .06); hp = podium(g3, 2, [ell(sx * 158, 622, 9, 7)]); terraces(sup(sx * 136, 622, 16, 19, 2.8, 36), 11, hp, 4, 2.6); terraces(sup(sx * 186, 624, 17, 18, 2.6, 36), 7, hp, 2, 2.4)
# ---------------- quarters: white dense-grid towers, dark slabs, on lawns with yards
# every quarter has its own family of materials, every house in it its own of them, its own shape, height, balconies and roof (v158)
R4 = random.Random(1580); QI = 0
CLR = dict(white=(1.24, 1.23, 1.19), cream=(1.22, 1.09, .86), terra=(.90, .37, .19), brick=(.60, .19, .12), ochre=(1.16, .74, .25), sage=(.52, .68, .44), teal=(.16, .52, .56), sky=(.56, .87, 1.20), navy=(.10, .19, .38),
    blush=(1.16, .72, .60), coral=(1.16, .40, .24), graph=(.17, .18, .20), wood=(.64, .35, .165), sand=(1.08, .84, .58), stone=(.86, .83, .77), copper=(.92, .44, .20), lime=(.72, .88, .30), plum=(.42, .20, .30))
ACC = ['white', 'terra', 'ochre', 'wood', 'teal', 'sky', 'graph', 'coral', 'sage', 'brick', 'navy', 'copper', 'sand', 'cream', 'lime', 'plum']     # as in shr_wall
GLS = dict(blue=(.34, .62, 1.05), deep=(.20, .36, .74), green=(.30, .78, .66), bronze=(1.10, .66, .34), rose=(1.05, .56, .52), silver=(.80, .92, 1.04), clear=(.70, .80, .85))
# (front, its colour, second colour, slabs, rails) : 2 set-back windows 21 brick 22 ribbons with panels 23 two-storey frames 24 tinted glass 3 dark slab
PALS = [
    [(2, 'white', 'terra', 'white', 'clear'), (21, 'brick', 'white', 'white', 'bronze'), (22, 'cream', 'wood', 'white', 'clear'), (24, 'blue', 'white', 'white', 'blue'), (23, 'terra', 'graph', 'terra', 'clear')],
    [(22, 'white', 'sky', 'white', 'blue'), (2, 'sky', 'white', 'white', 'blue'), (24, 'deep', 'white', 'white', 'blue'), (23, 'white', 'teal', 'white', 'green'), (21, 'sand', 'navy', 'sand', 'blue')],
    [(23, 'cream', 'wood', 'wood', 'clear'), (22, 'sage', 'white', 'white', 'green'), (2, 'white', 'sage', 'sage', 'clear'), (24, 'green', 'white', 'white', 'green'), (21, 'plum', 'sand', 'sand', 'bronze')],
    [(2, 'ochre', 'white', 'white', 'bronze'), (22, 'white', 'ochre', 'ochre', 'clear'), (23, 'graph', 'copper', 'copper', 'bronze'), (24, 'bronze', 'white', 'white', 'bronze'), (21, 'terra', 'cream', 'cream', 'clear')],
    [(22, 'blush', 'white', 'white', 'rose'), (2, 'coral', 'white', 'white', 'clear'), (23, 'white', 'coral', 'white', 'clear'), (24, 'silver', 'white', 'white', 'blue'), (21, 'brick', 'graph', 'graph', 'bronze')],
    [(23, 'white', 'lime', 'white', 'green'), (2, 'teal', 'white', 'white', 'blue'), (22, 'graph', 'lime', 'white', 'green'), (24, 'blue', 'white', 'white', 'blue'), (21, 'cream', 'terra', 'terra', 'clear')]]
def ringlite(p, h, out, th, tint):                                        # the edge of a floor going round a house: its face, above and below
    o = p.buffer(out, join_style=1, quad_segs=2)
    for r in rings(o)[:1]: walls('near', r, h - th, h, 0, tint, .3, cu=60, ch=60)
    g = o.difference(p.buffer(-.05)); flat('near', g, h, 0, tint, seed=.3); flat('near', g, h - th, 0, tint, up=False, seed=.3)
def flats(cx, cy, w, d, n, rot=0, k=2, tint=(1, 1, 1), low=True):
    p = rect(cx, cy, w, d, rot); plot(p); s = R.random(); fl = 3.15; h = H0 + 4.6; a = n - R.choice([2, 3, 4])
    pal = PALS[QI % len(PALS)]; i_ = flats.n % len(pal); flats.n += 1 + (R4.random() < .3); kd, c1, c2, sl, rl = pal[i_]
    if k == 3 and R4.random() < .5: kd, c1, c2, sl, rl = R4.choice([(24, 'deep', 'white', 'white', 'blue'), (3, 'graph', 'copper', 'copper', 'bronze'), (24, 'bronze', 'white', 'white', 'bronze'), (3, 'graph', 'white', 'white', 'clear')])
    n_ = n; n = int(round(n * R4.choice([.62, .8, .95, 1., 1.1, 1.25, 1.5]))) if kd != 24 else int(round(n * R4.uniform(1.25, 1.75))); n = max(min(n, 38), 9); a = max(n - (n_ - a) - R4.choice([0, 1, 3, 5]), 5)
    sd_ = (ACC.index(c2) + .04 + .92 * R4.random()) / 16.; T1 = GLS[c1] if kd == 24 else CLR[c1] if kd != 3 else (1., 1., 1.); T2 = CLR[c2]; TS = CLR[sl]; TG = tuple(x * 1.05 for x in GLS[rl])
    round_ = (kd == 24 and R4.random() < .6) or (kd in (22, 23) and R4.random() < .28 and min(w, d) > 14.5)
    block(p, H0, h, 9, tuple(.55 * x + .35 for x in (T2 if kd != 24 else (1, 1, 1))), seed=s, smooth=False); plate(p.buffer(.9, join_style=2).difference(p.buffer(-.1)), h - .5, h + .1, 0, TS, name='mid', smooth=False)
    body = sup(cx, cy, w / 2, d / 2, 3.4, 28) if round_ else p
    block(body, h, h + a * fl, kd, T1, seed=sd_, smooth=round_, parapet=.9, rt=TS)
    q = AF.rotate(box(cx - w / 2 + (w * .18 if s < .5 else 0), cy - d / 2 + d * .14, cx + w / 2 - (0 if s < .5 else w * .18), cy + d / 2 - d * .14), rot, origin=(cx, cy), use_radians=True)
    if round_: q = AF.scale(body, .80, .80)
    block(q, h + a * fl, h + n * fl, kd, T1, seed=sd_, smooth=round_, parapet=.9, rt=TS); r = AF.scale(q, .45, .5); block(r, h + n * fl, h + n * fl + 4.2, 0, T2, seed=s, smooth=False)
    units(p, h + a * fl - .9, 3); units(q, h + n * fl - .9, 3)
    # the roof: a pergola, a lantern that glows at night, or a garden
    zr = h + n * fl; top = R4.random(); b_ = q.bounds
    if top < .34:
        e_ = q.buffer(-.9, join_style=2); c_ = list(e_.exterior.coords)[:-1]; c_ = c_ if len(c_) < 9 else c_[::4]
        for x, y in c_: stick('mid', (x, y, zr - .9), (x, y, zr + 3.6), .13, 0, TS, 4)
        plate(e_.buffer(.4, join_style=2).difference(e_.buffer(-.35, join_style=2)), zr + 3.5, zr + 3.95, 0, TS, name='mid', smooth=False)
        for f in np.linspace(.12, .88, 7): x = b_[0] + (b_[2] - b_[0]) * f; plate(box(x - .09, b_[1] + .9, x + .09, b_[3] - .9).intersection(e_), zr + 3.6, zr + 3.9, 0, TS, smooth=False)
    elif top < .55: block(AF.scale(q, .72, .7), zr - .2, zr + 3.4, 1, (1, 1, 1), seed=sd_, smooth=False); plate(AF.scale(q, .80, .80), zr + 3.4, zr + 3.75, 0, TS, name='mid', smooth=False)
    zl = h + a * fl - .9                                                  # trees on the step of the house, and bushes along its edge
    st_ = p.buffer(-1.4).difference(q.buffer(.8)) if not round_ else body.buffer(-1.).difference(q.buffer(.5))
    for g_ in polys(st_):
        if g_.area < 14: continue
        flat('mid', g_.buffer(-.1), zl + .06, 17, (1, 1, 1), seed=.5); gb = g_.bounds
        for _ in range(12):
            x, y = R4.uniform(gb[0], gb[2]), R4.uniform(gb[1], gb[3])
            if g_.buffer(-.5).contains(Point(x, y)): ROOFT.append((x, y, zl, R4.choice([6, 8, 15, 15, 15]), R4.uniform(.30, .42)))
    P = np.array(shapely.geometry.polygon.orient(p).exterior.coords)
    for i in range(4):
        A, B = P[i], P[i + 1]; L = np.hypot(*(B - A)); t = (B - A) / L; m = np.array([t[1], -t[0]])
        if L > 14:
            door(A + t * L * (.5 if i % 2 == 0 else .3), t, m)
            for f in ((.2, .8) if L > 24 else (.78,)):
                if R.random() < .8: c = A + t * L * f + m * .93; w_ = R.uniform(2.1, 2.8); board(c - t * w_, c + t * w_, h - .72, h + .08)
    if round_:                                                             # white (or coloured) edges run round every floor
        ev = 1 if kd != 24 else R4.choice([1, 2])
        for j in range(ev, a, ev): ringlite(body, h + j * fl, .95 if kd != 24 else .5, .30, TS)
        for j in range(a + ev, n, ev): ringlite(q, h + j * fl, .8 if kd != 24 else .45, .30, TS)
        return
    if kd == 24:
        for e in (-1, 1):                                                  # fins at its corners
            for f in (-1, 1): plate(rect(cx + e * (w / 2 + .1), cy + f * (d / 2 + .1), .9, .9), h, h + a * fl + 2.2, 0, TS, name='mid', smooth=False)
        return
    way_ = R4.choice(['rows', 'shift', 'pair', 'long', 'rows'])               # balconies: one above the other, set over by half, in pairs, or along the whole front
    for i in (0, 2):
        A, B = P[i], P[i + 1]; L = np.hypot(*(B - A)); t = (B - A) / L; m = np.array([t[1], -t[0]]); fs = (.2, .5, .8) if L > 24 else (.3, .7)
        for j in range(1, a):
            if way_ == 'long': spans = [(.06, .94)] if j % 2 else [(.06, .46), (.54, .94)]
            else:
                hw = 2.4 / L; spans = [(f - hw, f + hw) for f in fs]
                if way_ == 'shift' and j % 2: spans = [(x + 2.9 / L, y + 2.9 / L) for x, y in spans if y + 2.9 / L < .97]
                if way_ == 'pair' and (j // 3) % 2: spans = spans[1:] if i == 0 else spans[:-1]
            for x, y in spans:
                c0, c1_ = A + t * L * x, A + t * L * y; q4 = Polygon([c0, c0 + m * 1.5, c1_ + m * 1.5, c1_]); plate(q4, h + j * fl - .18, h + j * fl, 0, TS, smooth=False)
                walls('near', [c0 + m * 1.45, c1_ + m * 1.45], h + j * fl, h + j * fl + 1.05, 14, TG, .3, closed=False, cu=99)
flats.n = 0; ROOFT = []
yards = []
def quarter(x0, y0, x1, y1, tall, dark=.25, n=None):
    """towers along the edges of a block, a green yard in the middle"""
    global QI; QI += 1; flats.n = 0
    g = box(x0, y0, x1, y1); yards.append(g); W = x1 - x0; Dp = y1 - y0; m = max(2, int(W // 46))
    for i in range(m):
        x = x0 + (i + .5) * W / m
        for y, e in ((y0 + 13, 1), (y1 - 13, -1)):
            f = int(tall * R.uniform(.78, 1.15)); k = 3 if R.random() < dark else 2; w = min(W / m - 14, 34); flats(x + R.uniform(-2, 2), y, w, 17 if k == 2 else 15, f, 0, k, (1, 1, 1) if k == 2 else (.9, .92, .95))
    if Dp > 95:
        for x in (x0 + 11, x1 - 11): flats(x, (y0 + y1) / 2, 16, min(Dp - 74, 40), int(tall * .8), 0, 2)
for sx in (-1, 1):
    e = 1 if sx > 0 else 0; a, b = (232, 338) if e else (-338, -232); quarter(a, 432, b, 535, 17, .5); quarter(a, 552, b, 655, 20, .25)
    a, b = (368, 476) if e else (-534, -368); quarter(a, 432, b, 535, 15, .3); quarter(a, 552, b, 655, 18, .2)
    if e: quarter(368, 760, 512, 895, 21, .1); quarter(368, 910, 512, 1040, 23, .2)
    else: quarter(-534, 760, -462, 895, 21, .1); quarter(-534, 910, -462, 1040, 23, .2)
for i, x in enumerate((556, 692, 828, 964, 1100, 1236, 1372, 1508)):
    b = x + 118
    QI = i + 1
    if i in (2, 5): yards.append(box(x, 420, b, 670)); [flats(x + 16, y, 16, 34, 19, 0, 2) for y in (450, 640)]; [flats(b - 16, y, 16, 34, 21, 0, 2) for y in (450, 640)]; g = sup(x + 59, 545, 27, 24, 3, 40); hp = podium(g, 2); tower_round(x + 59, 545, 15, 14, 0, 17, hp); continue
    quarter(x, 418, b, 536, (16, 19, 0, 22, 17, 0, 20, 15)[i], .22); quarter(x, 556, b, 674, (20, 16, 0, 18, 23, 0, 16, 19)[i], .15)
for i, x in enumerate((556, 720, 884, 1048, 1212, 1376, 1540)): quarter(x, 706, x + 140, 795, (18, 24, 20, 26, 19, 23, 17)[i], .15)
# ---------------- the silver tower with its steps, the mall with veins of blue glass, the dark twins (west of the round park)
def stepped(cx, cy):
    c = ell(cx, cy, 34, 26, 48); h = podium(c, 3); H = H0 + h; s = 1.
    for i, (a, n) in enumerate(((1, 13), (.86, 11), (.72, 9), (.56, 6))):
        p = sup(cx, cy, 19 * a, 17 * a, 3.2, 40); block(p, H, H + n * 4.2, 6, seed=.4); fins(p, H, H + n * 4.2 + 2.2, 1.9, .75, .22, (.86, .88, .92)); plate(p.buffer(.8).difference(p.buffer(-.05)), H + n * 4.2 - .5, H + n * 4.2 + .1, 0, name='mid'); H += n * 4.2
    stick('mid', (cx, cy, H), (cx, cy, H + 26), .8, 14, (.8, .82, .86), 8, .15); plot(c)
stepped(-405, 792)
mall = cat([(-452, 850), (-420, 842), (-385, 850), (-372, 890), (-374, 950), (-370, 1000), (-392, 1032), (-440, 1034), (-455, 1000), (-448, 940), (-456, 890)], 8, True); mall = Polygon(mall); plot(mall)
vein = [way([(-448, 862), (-420, 884), (-408, 930), (-412, 985), (-392, 1026)], 11), way([(-412, 940), (-392, 925), (-374, 905)], 8), ell(-411, 938, 11, 11)]
vein = unary_union(vein).intersection(mall.buffer(-1.2)); block(mall.difference(vein), H0, H0 + 15, 9, parapet=1.1); block(vein, H0, H0 + 12.6, 13, roof=13); fins(mall, H0 + 5, H0 + 16, 1.6, .7, .2)
for cx, cy, a, b, n, k in ((-430, 905, 11, 19, 24, 3), (-398, 975, 12, 17, 21, 3)):
    p = sup(cx, cy, a, b, 3, 36); block(p, H0 + 14, H0 + 14 + n * 3.8, 3, (.62, .60, .62)); bands(p, H0 + 14, H0 + 14 + n * 3.8, 3.8, .55, .22, (.9, .9, .93)); plate(p.buffer(.7), H0 + 14 + n * 3.8, H0 + 15 + n * 3.8, 0, name='mid')
# ---------------- skyline: one long terraced podium, nine towers, the golden one in the middle
sky = Polygon(list(map(tuple, cat([(-520, 1092), (-300, 1086), (-100, 1092), (0, 1084), (100, 1092), (300, 1086), (505, 1092)], 8))) + [(505, 1192), (-520, 1192)]); hp = podium(sky, 2, gates=[box(x - 15., 1070, x + 15., 1206) for x in (-352, 352)])
sk2 = Polygon([(x, y + 14) for x, y in cat([(-480, 1092), (-300, 1086), (-60, 1094), (60, 1094), (300, 1086), (470, 1092)], 8)] + [(470, 1184), (-480, 1184)]); block(sk2, H0 + hp, H0 + hp + 6, 9, parapet=1.); bands(sk2, H0 + hp, H0 + hp + 6, 6, 1.6, .8, name='mid')
B0 = H0 + hp + 6
def loggias(p, h0, n, fl, m):
    P = LineString(p.exterior.coords)
    for i in range(m):
        f = R.randint(3, n - 5); d = P.length * R.random(); a = np.array(P.interpolate(d).coords[0]); b = np.array(P.interpolate((d + 7) % P.length).coords[0]); t = b - a; L = np.hypot(*t); t /= L; nrm = np.array([t[1], -t[0]]) * (1 if shapely.is_ccw(P) else -1)
        q = [a + nrm * .35, b + nrm * .35]; walls('mass', q if shapely.is_ccw(P) else q[::-1], h0 + f * fl, h0 + (f + 2) * fl, 8, (1, 1, 1), R.random(), closed=False, cu=99, ch=99, smooth=False)
def cyl_tower(cx, cy, a, b, n, slope=0.):
    p = ell(cx, cy, a, b, 44); h1 = B0 + n * 4; plot(p); s = R.random(); topf = lambda x, y: h1 + slope * (x - cx)
    for r in rings(p): walls('mass', r, B0, h1, 4, (1, 1, 1), s, cu=6, top=topf)
    flat('mass', p, h1 - 6 - abs(slope) * a, 7); 
    for r in rings(p.buffer(-.3)): walls('mass', r, h1 - 6 - abs(slope) * a, h1, 0, (.75, .78, .8), s, out=-1, cu=6, top=topf)
    SOLID.append((p, B0, h1)); fins(p, B0, h1 - abs(slope) * a, 2.7, .5, .16, (.9, .93, .97)); loggias(p, B0, n, 4., 4)
def concave(cx, cy, w, d, n, sag, rot=0):
    x = np.linspace(-w / 2, w / 2, 13); f = np.c_[x, -d / 2 + sag * (1 - (2 * x / w) ** 2)]; bk = np.c_[x[::-1], d / 2 + sag * .5 * (1 - (2 * x[::-1] / w) ** 2)]; p = AF.translate(AF.rotate(Polygon(np.r_[f, bk]), rot, origin=(0, 0), use_radians=True), cx, cy); plot(p)
    h1 = B0 + n * 3.9; topf = lambda X, Y: h1 + 9 * (abs(X - cx) / w * 2) ** 2; s = R.random()
    for r in rings(p): walls('mass', r, B0, h1, 16, (1, 1, 1), s, cu=5, top=topf)
    flat('mass', p, h1 - 1, 7); SOLID.append((p, B0, h1)); bands(p, B0, h1, 3.9, .5, .2); loggias(p, B0, n, 3.9, 3)
def octa(cx, cy, w, d, n, rot):
    """the dusk towers: glass with fine white lines, corners cut, lit loggias let into it"""
    c = 4.5; p = Polygon([(-w / 2 + c, -d / 2), (w / 2 - c, -d / 2), (w / 2, -d / 2 + c), (w / 2, d / 2 - c), (w / 2 - c, d / 2), (-w / 2 + c, d / 2), (-w / 2, d / 2 - c), (-w / 2, -d / 2 + c)]); p = AF.translate(AF.rotate(p, rot, origin=(0, 0), use_radians=True), cx, cy); plot(p); s = R.random()
    m = int(n * .62); block(p, B0, B0 + m * 3.9, 4, seed=s, smooth=False); bands(p, B0, B0 + m * 3.9, 3.9, .4, .3, (.9, .9, .94)); q = AF.scale(p, .84, .86); block(q, B0 + m * 3.9, B0 + n * 3.9, 4, seed=s + .1, smooth=False, parapet=2.); bands(q, B0 + m * 3.9, B0 + n * 3.9, 3.9, .4, .3, (.9, .9, .94)); loggias(p, B0, m, 3.9, 5); loggias(q, B0 + m * 3.9, n - m, 3.9, 2)
cyl_tower(-88, 1138, 17, 17, 43, .35); concave(92, 1138, 44, 24, 45, 6); concave(168, 1140, 42, 23, 37, 6, -.06); cyl_tower(-164, 1142, 15, 15, 36, -.3)
octa(-240, 1140, 30, 30, 34, .3); octa(246, 1140, 30, 30, 33, -.3); octa(-312, 1142, 30, 28, 40, .1); octa(318, 1142, 30, 28, 42, -.1); octa(-392, 1142, 28, 28, 30, .5); octa(392, 1142, 28, 28, 28, -.5); cyl_tower(-462, 1142, 14, 14, 27, .3); cyl_tower(455, 1142, 14, 14, 29, -.3)
def gold(cx, cy):
    HT = 232.; plot(ell(cx, cy, 24, 20)); hh = np.linspace(0, 1, 40)
    def rad(z): return np.interp(z, [0, .12, .35, .6, .8, .93, 1.], [.80, .92, 1., .97, .84, .66, .50])
    a = np.linspace(0, 2 * math.pi, 56, endpoint=False)
    core = [np.c_[cx + 21 * rad(z) * np.cos(a), cy + 16 * rad(z) * np.sin(a), B0 + z * HT * (.93 + .045 * np.cos(a))] for z in hh]; loft('mass', core, 19, WH, .2)
    for g0, g1, top, lift in ((-1.05, 1.62, 1.0, 1.4), (2.02, 4.95, .955, 1.4)):                                  # two shells of gold with a slit of blue between
        t = np.linspace(g0, g1, 30); e = np.abs(np.linspace(-1, 1, 30)); arch = np.clip(1 - (np.abs(np.linspace(-1, 1, 30)) / .34) ** 2, 0, 1)
        sec = []
        for z in hh:
            zz = z * HT * (top - .075 * e ** 2) + (1 - z) * 26 * np.sqrt(arch) * (1 if lift else 0); zr = rad(zz / HT); k = 1 + .10 * (1 - .4 * e); sec.append(np.c_[cx + 21 * zr * np.cos(t) * k + 1.2 * np.cos(t), cy + 16 * zr * np.sin(t) * k + 1.2 * np.sin(t), B0 + zz])
        loft('mass', sec, 5, (1, 1, 1), .6, closed=False); loft('mass', sec, 5, (.7, .7, .7), .6, closed=False, flip=True)
    p = ell(cx, cy, 20, 15, 32); flat('mass', AF.scale(p, .5, .5), B0 + HT * .9, 7); SOLID.append((p, B0, B0 + HT)); block(ell(cx, cy, 27, 22, 48), B0, B0 + 7, 9, roof=0)
gold(0, 1142)
# ---------------- the raised line, its station and a train
VY = 704.; VH = H0 + 9.2
for x0, x1 in ((-560, 537),): plate(box(x0, VY - 5.2, x1, VY + 5.2), VH - 1.6, VH, 12, name='mass', smooth=False); [plate(box(x0, VY + y - .2, x1, VY + y + .2), VH, VH + 1.15, 12, name='mass', smooth=False, under=False) for y in (-5, 5)]; [plate(box(x0, VY + y - .07, x1, VY + y + .07), VH, VH + .2, 14, (.45, .40, .36), smooth=False, under=False) for y in (-3.1, -1.7, 1.7, 3.1)]
for x in [-558, -532] + list(range(-505, 440, 30)) + [463, 535.6]:
    if abs(x) < 40 or abs(abs(x) - 352) < 18: continue
    p = sup(x, VY, 1.1, 1.5, 4, 12); block(p, H0, VH - 3.4, 12, roof=None); loft('mass', [np.c_[x + a * np.cos(t), VY + b * np.sin(t), np.full(12, h)] for t in [np.linspace(0, 2 * math.pi, 12, endpoint=False)] for a, b, h in ((1.1, 1.5, VH - 3.6), (1.3, 2.8, VH - 2.5), (1.5, 4.8, VH - 1.55))], 12)
t = np.linspace(0, 2 * math.pi, 64, endpoint=False)                                                      # a shell of pale diamonds, drawn out along the line, glass under it
def se(x, e): return np.sign(x) * np.abs(x) ** e
S_ = []
for q in np.linspace(0, 1, 16):
    ph = -.62 + q * (math.pi / 2 + .62); r = math.cos(ph) ** .55; S_.append(np.c_[44 * r * se(np.cos(t), .9), VY + 23 * r * se(np.sin(t), .9), np.full(64, VH + 4.4 + 9.6 * math.sin(ph))])
loft('mass', S_, 11, WH, .4); plot(ell(0, VY, 40, 21)); g = ell(0, VY, 36, 11.3, 48); block(g, H0, VH + 1.5, 9, roof=None); plate(ell(0, VY, 41, 20.5, 48).difference(g), VH - .9, VH - .2, 0, name='mid')
def train(x, y, nm):
    for i in range(4):
        cx = x + i * 21.6; p = sup(cx, y, 10.5, 1.5, 9, 28); block(p, VH + .5, VH + 4.1, 15, (1, 1, 1), roof=0, solid=False, seed=.5, name=nm)
train(-32.4, VY - 2.4, 'train0'); train(-32.4, VY + 2.4, 'train1')
# ---------------- on the island: the arena's shell, white flowers on the water, pavilions, slides
for i in range(6):                                                                  # the arena: a floor of sand, steps of pale stone round it, open to the east
    g = lob(*ARENA, 14 + 1.9 * (i + 1), 10 + 1.75 * (i + 1), 5, .06).difference(lob(*ARENA, 14 + 1.9 * i, 10 + 1.75 * i, 5, .06)).difference(Polygon([ARENA, (ARENA[0] + 60, ARENA[1] - 26), (ARENA[0] + 60, ARENA[1] + 26)]))
    block(g, H0 - .1, H0 + .16 + .42 * (i + 1), 12, (1.06, 1.03, .96), roof=0, name='mid', rt=(.92, .88, .80), solid=i % 2 == 1)
plot(dome)
def petals(cx, cy, r, h, n=5, amp=.17, rot=0., name='mid'):
    S_ = []
    for ph in np.linspace(0, 1.50, 10):
        k = math.cos(ph) ** .62; t = np.linspace(0, 2 * math.pi, 60, endpoint=False); a_ = 1 + amp * np.cos(n * t) * (1 - .5 * math.sin(ph)); z = h * math.sin(ph) * (1 + .16 * np.cos(n * t) * math.cos(ph)); x, y = r * k * a_ * np.cos(t), r * .82 * k * a_ * np.sin(t)
        S_.append(np.c_[cx + x * math.cos(rot) - y * math.sin(rot), cy + x * math.sin(rot) + y * math.cos(rot), H0 + .25 + z])
    loft(name, S_, 18, WH, R.random()); g = Polygon(S_[0][:, :2]); plate(g.buffer(.5).difference(g.buffer(-.4)), H0, H0 + .55, 0, name=name); plot(g.buffer(1.)); SOLID.append((g, H0, H0 + h * .7))
def dish(cx, cy, r, h):
    stick('mid', (cx, cy, H0), (cx, cy, H0 + h - .16 * r), r * .085, 0, WH, 12, r * .20); t = np.linspace(0, 2 * math.pi, 48, endpoint=False); f = [np.c_[cx + r * q * np.cos(t), cy + r * q * np.sin(t), np.full(48, H0 + h + .20 * r * q ** 2.2 - .2 * r)] for q in (.02, .3, .55, .8, 1.)]
    loft('mid', f, 18, WH, R.random(), flip=True); loft('mid', [q - [0, 0, .35] for q in f], 0, (.80, .84, .90), .3); plate(ell(cx, cy, r + .3, r + .3, 48).difference(ell(cx, cy, r - .15, r - .15, 48)), H0 + h - .35, H0 + h + .1, 0, name='mid'); plot(ell(cx, cy, 2.2, 2.2, 12)); SOLID.append((ell(cx, cy, 1.4, 1.4, 10), H0, H0 + h * .8))
def wheel(cx, cy, hub, r=26.5):
    P_ = lambda a, q, o: (cx + q * math.cos(a), cy + o, H0 + hub + q * math.sin(a)); m = 48; K = 24
    for o in (-1.5, 1.5):
        for q, w_ in ((r, .20), (r - 2.4, .12)): [stick('wheel', P_(i * 2 * math.pi / m, q, o), P_((i + 1) * 2 * math.pi / m, q, o), w_, 0, (.93, .94, .95), 5) for i in range(m)]
        [stick('wheel', P_(i * 2 * math.pi / K, 1.2, o * .5), P_(i * 2 * math.pi / K, r, o), .06, 14, (.9, .9, .9), 4) for i in range(K)]
    for i in range(K):
        a = (i + .5) * 2 * math.pi / K; c_ = np.array(P_(a, r + 1.3, 0)); stick('wheel', P_(a, r, -1.5), P_(a, r, 1.5), .10, 0, WH, 4); loft('wheel', [np.c_[c_[0] + 1.35 * math.cos(p_) * np.cos(q_), c_[1] + 1.35 * math.cos(p_) * np.sin(q_), np.full(10, c_[2] + 1.35 * math.sin(p_))] for q_ in [np.linspace(0, 2 * math.pi, 10, endpoint=False)] for p_ in np.linspace(-1.5, 1.5, 6)], 16 if i % 2 else 0, ((.95, .95, .95), (.88, .26, .10), (.95, .95, .95), (.16, .36, .72))[i % 4], .3)
    stick('mid', (cx, cy - 2.6, H0 + hub), (cx, cy + 2.6, H0 + hub), .9, 0, WH, 12)
    for o in (-3.2, 3.2):
        for sd in (-9.5, 9.5): stick('mid', (cx + sd, cy + o * 1.7, H0), (cx, cy + o * .7, H0 + hub), .55, 0, WH, 8, .38)
    block(rect(cx, cy, 11, 6), H0, H0 + .7, 12, roof=0, name='mid')
wheel(*WHEEL); petals(-22, 353, 12.5, 6.2, 5, .20, .3); dish(-118, 96, 12, 11); dish(206, 150, 13, 12); dish(92, 176, 9, 9)
flat('ground', ell(-26, 353, 20.5, 15.5).difference(ell(-26, 353, 16.8, 12.2)), H0 + .15, 10); RINGW = ell(-26, 353, 20.5, 15.5)
def parasol(x, y, tint, h=H0): stick('mid', (x, y, h), (x, y, h + 2.35), .035, 14, (.8, .8, .8), 4); t = np.linspace(0, 2 * math.pi, 8, endpoint=False); c_ = np.c_[x + 1.55 * np.cos(t), y + 1.55 * np.sin(t), np.full(8, h + 2.05)]; q_ = np.c_[x + .04 * np.cos(t), y + .04 * np.sin(t), np.full(8, h + 2.62)]; loft('mid', [c_, q_], 0, tint, .3); loft('mid', [c_, q_], 0, tuple(.6 * z for z in tint), .3, flip=True)
for g, n_ in [(ell(-46, 64, 29, 16.5, rot=.25), 16), (ell(74, 57, 26, 14), 14), (ell(-120, 172, 24, 5.5, rot=.1), 12), (ell(120, 170, 24, 5.5, rot=-.1), 12), (ell(-240, 78, 33, 15, rot=.2), 9)]:
    L_ = g.exterior
    for i in range(n_):
        q = L_.interpolate((i + R.uniform(-.25, .25)) / n_, normalized=True); parasol(q.x, q.y, R.choice(((.96, .95, .92), (.96, .95, .92), (.90, .36, .14), (.20, .42, .70))))
        for d_ in (-1.1, 1.1): block(rect(q.x + d_, q.y + .3, .62, 1.75, R.uniform(-.2, .2)), H0 + .2, H0 + .42, 0, (.95, .94, .90), roof=0, name='near', solid=False)
def flower(cx, cy, r, h, n=9, base=1.2):
    stick('mid', (cx, cy, base - 2), (cx, cy, base + h * .55), r * .10, 0, WH, 10, r * .16)
    for i in range(n):
        a = i * 2 * math.pi / n; tt = np.linspace(0, 1, 7); w = np.sin(np.clip(tt * 1.08 + .06, 0, 1) * math.pi) * r * .33; rr = r * (.12 + .95 * tt); z = base + h * (.55 + .55 * tt - .35 * tt ** 2)
        c, s = math.cos(a), math.sin(a); L_ = np.c_[cx + rr * c - w * s, cy + rr * s + w * c, z + .3]; M_ = np.c_[cx + rr * c, cy + rr * s, z - .35 * r * .1]; Q_ = np.c_[cx + rr * c + w * s, cy + rr * s - w * c, z + .3]
        loft('mid', np.stack([L_, M_, Q_]), 0, WH, .2, closed=False); loft('mid', np.stack([L_, M_, Q_]), 0, (.85, .88, .9), .2, closed=False, flip=True)
flower(-214, 232, 13, 8); flower(-252, 262, 9, 4, 12); flower(226, 238, 12, 6, 11)
def leafroof(cx, cy, a, b, h, rot):
    x = np.linspace(-1, 1, 13); f = [np.array([(px * a, s * b * (1 - px * px) ** .7, H0 + h * (.35 + .65 * (1 - s * s)) * (1 - .55 * px * px)) for px in x]) for s in np.linspace(-1, 1, 7)]; c, s = math.cos(rot), math.sin(rot); f = [np.c_[cx + q[:, 0] * c - q[:, 1] * s, cy + q[:, 0] * s + q[:, 1] * c, q[:, 2]] for q in f]
    loft('mid', f, 11, WH, .3, closed=False); loft('mid', f, 0, (.8, .82, .85), .3, closed=False, flip=True); p = AF.rotate(ell(cx, cy, a * .72, b * .6, 24), rot, origin=(cx, cy), use_radians=True); block(p, H0, H0 + h * .55, 9, roof=None, name='mid'); plot(p)
petals(-262, 112, 15, 7.5, 5, .2, .35); petals(-150, 58, 12, 6.5, 4, .22, -.3); petals(176, 64, 14, 7.5, 5, .2, .25); petals(262, 92, 15, 8, 6, .16, -.3); petals(-330, 100, 10, 5, 5, .2, .6); petals(330, 74, 10, 5, 4, .2, -.4); petals(-258, 838, 12, 6, 5, .2, .4); petals(258, 972, 12, 6, 5, .2, .5); leafroof(620, 260, 24, 10, 8, .3); petals(1160, 150, 14, 8, 5, .2, -.3); leafroof(1400, 330, 22, 9, 8, .4)
for cx, cy, r, col, z in ((-74, 78, 7, (.78, .10, .10), 11), (-64, 90, 5.5, (.10, .36, .72), 9), (-82, 64, 5, (.95, .72, .08), 8), (-58, 46, 6, (.12, .55, .42), 9)):      # water slides
    a = np.linspace(0, 5.4 * math.pi, 64); pth = np.c_[cx + r * np.cos(a) * (1 + .12 * np.sin(a * .5)), cy + r * np.sin(a), H0 + z * (1 - a / a[-1]) + .8]
    d = np.gradient(pth, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]; n1 = np.cross(d, [0, 0, 1.]); n1 /= np.linalg.norm(n1, axis=1)[:, None]; n2 = np.cross(n1, d); b = np.linspace(-math.pi, 0, 7); loft('mid', [pth + .8 * (math.cos(q) * n1 + math.sin(q) * n2) for q in b], 0, col, .3, closed=False); loft('mid', [pth + .8 * (math.cos(q) * n1 + math.sin(q) * n2) for q in b], 0, col, .3, closed=False, flip=True)
    for q in range(0, 64, 9): stick('near', (*pth[q, :2], H0), tuple(pth[q] - [0, 0, .7]), .10)
# ---------------- the orange walk: a deck on slim legs with white rails
for w, b in orange:
    c = cat(w, 12); d = np.gradient(c[:, :2], axis=0); d /= np.maximum(np.hypot(*d.T), 1e-6)[:, None]; m = np.c_[-d[:, 1], d[:, 0]]; z = H0 + c[:, 2] + .12; l_ = np.c_[c[:, :2] + m * b / 2, z]; r_ = np.c_[c[:, :2] - m * b / 2, z]; lo = np.minimum(.75, c[:, 2] + .3)[:, None] * [0, 0, 1.]
    loft('deck', [r_, l_], 10, (.86, .24, .07), .3, closed=False, flip=False); loft('deck', [l_, l_ - lo], 0, WH, .3, closed=False); loft('deck', [r_ - lo, r_], 0, WH, .3, closed=False); loft('deck', [l_ - lo, r_ - lo], 0, (.9, .9, .9), .3, closed=False)
    hi = c[:, 2] > .9; over = unary_union([way([p_[:2] for p_ in w2], b2) for w2, b2 in orange if w2 is not w])        # (no rail where another walk joins)
    for sd in (l_, r_):
        ok_ = [bool(hi[i]) and not over.contains(Point(sd[i, :2])) for i in range(len(c))]; runs = [list(g) for k_, g in __import__('itertools').groupby(range(len(c)), key=lambda i: ok_[i]) if k_]
        for s_ in runs:
            if len(s_) < 3: continue      # seen from both sides, measured from the deck up wherever it climbs
            q_ = sd[s_[0]:s_[-1] + 1]; n_ = len(q_); t_ = np.gradient(q_[:, :2], axis=0); t_ /= np.maximum(np.hypot(*t_.T), 1e-6)[:, None]; x_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q_, axis=0), axis=1))]; i_ = np.arange(n_ - 1); f_ = np.concatenate([np.c_[i_, i_ + 1, i_ + n_ + 1], np.c_[i_, i_ + n_ + 1, i_ + n_]])
            for g_ in (1, -1): put('near', np.concatenate([q_, q_ + [0, 0, 1.15]]), np.tile(np.c_[t_[:, 1], -t_[:, 0], t_[:, 0] * 0] * g_, (2, 1)), np.c_[np.r_[x_, x_], np.r_[x_ * 0, x_ * 0 + 1.15]], 14, f_ if g_ > 0 else f_[:, ::-1], (.75, .85, .9), .3)
    D_ = np.r_[0, np.cumsum(np.hypot(*np.diff(c[:, :2], axis=0).T))]
    for q in np.arange(9, D_[-1], 17):
        i = int(np.searchsorted(D_, q)); p = Point(c[i, :2])
        if i < len(c) and c[i, 2] > 2 and not road.contains(p): stick('mid', (*c[i, :2], -1.5 if lagoon.contains(p) else H0), (*c[i, :2], z[i] - .7), .38, 0, WH, 8, .55)
for (x, y, q), r, tn in zip(OV, deckr, ((.10, .16, .52), (.80, .84, .90))):
    plate(r, H0 + 6.4, H0 + 7.05, 0, name='deck'); flat('deck', r.buffer(-.7), H0 + 7.09, 12 if tn[0] > .5 else 18, tn if tn[0] > .5 else WH); [walls('near', w_, H0 + 7.05, H0 + 8.15, 14, (.75, .85, .9), .3) for w_ in rings(r.intersection(r).difference(ofoot.buffer(-.2)).buffer(0))[:1] if False]
    for a in np.arange(8) * math.pi / 4 + .2: c_, s_ = 16.6 * math.cos(a), 11.3 * math.sin(a); X_, Y_ = x + c_ * math.cos(q) - s_ * math.sin(q), y + c_ * math.sin(q) + s_ * math.cos(q); stick('mid', (X_, Y_, -1.5), (X_, Y_, H0 + 6.4), .34, 0, WH, 8, .5)
    for w_ in rings(r): L_ = LineString(w_).difference(ofoot.buffer(.1)); [walls('near', list(g.coords), H0 + 7.05, H0 + 8.15, 14, (.75, .85, .9), .3, closed=False) for g in getattr(L_, 'geoms', [L_]) if g.length > .5]
g_ = ell(3, 403, 23, 25.5, 64).difference(ofoot.buffer(-.1)); plate(ell(3, 403, 23.5, 26, 64).difference(ell(3, 403, 22.7, 25.2, 64)).difference(ofoot.buffer(-.1)), H0 + 5.5, H0 + 6.5, 0, name='deck'); flat('deck', g_, H0 + 6.35, 18, (.8, .9, 1), seed=.77); flat('deck', g_, H0 + 5.9, 0, (.80, .84, .88), up=False)
for x, y in ((-9, 380.9), (15, 380.9), (-9, 425.1), (15, 425.1)): stick('mid', (x, y, H0), (x, y, H0 + 5.6), .42, 0, WH, 10, .7); SOLID.append((ell(x, y, .5, .5, 8), H0, H0 + 5.5))
# gates between the river and the lagoon
for u0 in (-486, 486): y = bank(u0) + 14; plate(box(u0 - 4, y - 14, u0 + 4, y + 46), H0 - .2, H0 + .5, 0, name='mass', smooth=False); [block(box(u0 - 5, y + q - 1.4, u0 + 5, y + q + 1.4), -2, H0 + 6, 0) for q in (-12, 6, 24, 44)]; plate(box(u0 - 5, y - 14, u0 + 5, y + 46), H0 + 6, H0 + 7, 0, name='mass', smooth=False)
# ---------------- the ground by kinds: 0 lawn 1 pale paving 2 grey paving 3 asphalt 4 white line 5 yellow line 6 sand 7 shrubs 8 kerb 9 orange track 10 plaza stone
built = unary_union(BLK); water = unary_union([lagoon] + ipond + ponds + [essp]); paving = unary_union([promA, promN, ringP] + paths + isp + plaza); grey = unary_union([way([(540, 545), (1640, 545)], 7), way([(540, 360), (1100, 352), (1690, 360)], 6), way([(560, 40), (700, 60), (880, 40)], 6), way([(920, 60), (1100, 90), (1300, 130), (1500, 180), (1690, 220)], 6), way([(560, 200), (720, 170), (885, 210)], 5), way([(915, 210), (1100, 230), (1350, 270), (1690, 300)], 5), way([(700, 60), (720, 170), (700, 300), (720, 380)], 4), way([(1100, 90), (1110, 230), (1090, 380)], 4), way([(1300, 130), (1320, 265), (1300, 380)], 4), way([(1500, 180), (1510, 290), (1490, 380)], 4)] + [box(x - 4, 412, x + 4, 680) for x in (683, 819, 955, 1091, 1227, 1363, 1499)] + [promI.difference(promN), way([(0, 322), (0, 386)], 26).difference(promA)])
walkA = unary_union([box(-560, 376, 534, 384), box(-560, 422, 534, 430), box(-560, 656, 534, 664), box(-560, 744, 534, 752), box(-560, 1043, 534, 1050), box(-560, 1071, 534, 1086), box(-560, 1192, 534, 1206)] + [c.buffer(5) for c in cross]).difference(unary_union([road, corr]))
fore = unary_union([unary_union([sup(sx * 158, y, 64, 46, 5, 40) for y in (462, 545, 622)]).buffer(3).buffer(-3) for sx in (-1, 1)] + [mall.buffer(12), ell(-405, 792, 46, 38), ell(0, VY, 52, 34)])
yw = unary_union([unary_union([g.buffer(-24).difference(g.buffer(-27)), g.buffer(-3).difference(g.buffer(-6))] + [box(g.centroid.x - 1.5, g.bounds[1], g.centroid.x + 1.5, g.bounds[3])]) for g in yards])
east_ = [way([(540, 545), (1640, 545)], 7), way([(540, 360), (1100, 352), (1690, 360)], 6)] + [box(x - 4, 412, x + 4, 680) for x in (683, 819, 955, 1091, 1227, 1363, 1499)]
land = land.difference(built.difference(unary_union(GATE)).buffer(-.5)); L0 = land.difference(unary_union([water, road]))
isl0 = isl.difference(built.buffer(-.5)); allw = unary_union([walkA, fore]).intersection(land).difference(unary_union([road, water])); L1 = unary_union([L0.difference(lag0.buffer(.01)), isl0.difference(water)])
p1 = paving.intersection(L1); g2 = unary_union([grey, allw, yw]).intersection(L1).difference(p1); sand = unary_union(beach + [lob(*ARENA, 14.2, 10.2, 5, .06)]).difference(water); emb1 = unary_union([essA.difference(essB), essR]); paving = paving.union(emb1); p1 = paving.intersection(L1).difference(sand); g2 = g2.difference(unary_union([p1, sand, essB])); s6 = unary_union([sand, essB, RINGW]); plz = unary_union([ringP]).intersection(L1)
bed = []
for i in range(420):
    q = Point(R.uniform(-330, 330), R.choice([R.uniform(430, 655), R.uniform(760, 1036), R.uniform(330, 374), R.uniform(20, 190)])); bed.append(ell(q.x, q.y, R.uniform(3, 7), R.uniform(1.2, 2.6), 12, R.uniform(0, 3)))
s7 = unary_union(bed + [m.buffer(-1.0) for m in med if m.area > 200]).intersection(unary_union([L1] + med)).difference(unary_union([p1, g2, s6, ofoot.buffer(1)])); g0 = unary_union([L1] + med).difference(unary_union([p1, g2, s6, s7]))
G_ = 60; PART = 'ground'; exec(open(__file__.replace('gen.py', 'more.py')).read())
CYC = unary_union([box(-538, y0, 476, y1) for y0, y1 in ((379.4, 381.7), (424.4, 426.7), (659.4, 661.7), (746.4, 748.7))]).difference(unary_union([road.buffer(.3), box(-9, 370, 9, 760), RINGW, corr] + cross)).intersection(allw)
for q in polys(CYC): b_ = q.bounds; [flat('ground', box(b_[0], y - .05, b_[2], y + .05), H0 + .155, 4, grid=G_) for y in (b_[1] + .05, b_[3] - .05)]
flat('ground', sand, H0 + .15, 11, grid=G_); flat('ground', essB, H0 + .15, 12, grid=G_)
for k, g in ((0, g0.difference(CYC)), (1, p1), (2, g2.difference(CYC)), (9, CYC), (7, s7.difference(CYC))): flat('ground', g, H0 + (.14 if k not in (3,) else 0), k, grid=G_)
for k, g, h_ in MORE_G: flat('ground', g, H0 + h_, k, grid=G_)
flat('ground', road.intersection(box(-560, 300, 534, 1300)), H0, 3, grid=G_)
kerb = [r for p in polys(road.intersection(box(-560, 300, 534, 1300))) for r in rings(p)]
kerb = [list(q.coords) for r in kerb for q in (lambda g: [g] if g.geom_type == 'LineString' else list(getattr(g, 'geoms', [])))(LineString(r).difference(corr.buffer(.4))) if q.length > .5]
for r in kerb: walls('ground', r, H0 - .02, H0 + .15, 8, out=-1, smooth=False, cu=80, closed=tuple(r[0]) == tuple(r[-1])); flat('ground', LineString(r).buffer(.17, join_style=2).difference(road), H0 + .155, 8, grid=G_)
for g, z0, z1 in ((lagoon, 1.15, H0 + .14),):
    for p in polys(g):
        for r in rings(p): walls('ground', r, z0 - 1.5, z1 + .32, 8, out=-1, smooth=True, cu=60)
        flat('ground', LineString(p.exterior.coords).buffer(.55).difference(p), z1 + .32, 8, grid=G_)
for g in ipond + ponds + polys(essp):
    for r in rings(g): walls('ground', r, H0 - .5, H0 + .24, 1, out=-1, cu=60)
    flat('ground', g.buffer(.45).difference(g), H0 + .24, 1, grid=G_)
flat('water', lagoon, 1.15, 0, grid=G_); flat('water', unary_union(ipond + ponds + [essp]), H0 - .12, 1, grid=G_)
walls('ground', Polygon(land.exterior.coords if land.geom_type == 'Polygon' else max(polys(land), key=lambda p: p.area).exterior.coords).exterior.coords, -3., H0 + .14, 8, smooth=True, cu=60)
# paint on the streets, and who goes along them
lines = []
exec(open(__file__.replace('gen.py', 'streets.py')).read())
for k in (4, 5): flat('ground', unary_union([g for q, g in lines if q == k]).intersection(road), H0 + .012, k, grid=G_)
# ---------------- trees and lamps
no = unary_union([built.buffer(3.2), road.buffer(1.2), water.buffer(1.6), paving.buffer(.6), grey.buffer(.6), ofoot.buffer(2.0), s6, box(-560, VY - 7, 640, VY + 7), corr.buffer(1.5)]); shapely.prepare(no); shapely.prepare(land); shapely.prepare(isl)
seen_ = {}
import shapely.prepared as _sp
hard_ = _sp.prep(unary_union([road.buffer(.5), CYC.buffer(.45)]))           # nothing grows out of the asphalt or the cycle track
def plant(u, v, k, s, aut=0., gap=5., free=False):
    c = (int(u // 6), int(v // 6))
    if any((u - a) ** 2 + (v - b) ** 2 < gap * gap for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b in seen_.get((c[0] + i, c[1] + j), ())): return False
    p = Point(u, v)
    if hard_.contains(p) or not free and no.contains(p) or not (land.contains(p) or isl.contains(p)): return False
    seen_.setdefault(c, []).append((u, v)); tree(u, v, k, s, aut); return True
def in_way(u, v, more=6.): return in_junction(u, v, more)
def rowu(y, x0, x1, st, kinds, s, off=0., free=True):                      # along an avenue: one kind, a gap now and then where a tree has died or a gate is
    x = x0 + off
    while x < x1:
        if not in_way(x, y) and R.random() > .07 and not grey_only(x, y): plant(x + R.uniform(-.4, .4), y, R.choice(kinds), R.uniform(*s), 1. if R.random() < .03 else 0., 5, free)
        x += st
def grey_only(x, y): return built.buffer(2.2).contains(Point(x, y)) or corr.buffer(1.2).contains(Point(x, y)) or RINGW.buffer(1).contains(Point(x, y)) or abs(x) < 16 and y < 1000
def rowv(x, y0, y1, st, kinds, s):
    for y in np.arange(y0, y1, st):
        if not in_way(x, y) and R.random() > .08 and not grey_only(x, y): plant(x, y + R.uniform(-.4, .4), R.choice(kinds), R.uniform(*s), 1. if R.random() < .04 else 0., 5, True)
for y, k_ in ((383.0, (6, 7)), (423.0, (6, 7)), (663.0, (7, 6)), (745.0, (7, 6)), (1048.8, (8, 9)), (1072.7, (6, 6))): rowu(y, -536, 470, 9.5 if k_[0] != 8 else 8.5, k_, (.68, .92))
for y in (694.4, 713.6): rowu(y, -528, 466, 11, (8, 9), (.72, .9), 3 if y > 700 else 0)
for x in (-364.2, -339.8, 339.8, 364.2): rowv(x, 432, 1200, 10.5, (0, 1, 2) if x < 0 else (8, 9), (.72, .95))
for x in (-539.2, 517.): rowv(x, 432 if x < 0 else 760, 1200, 11, (6, 7), (.6, .8))
MIX = [((6, 7), .34), ((8, 9), .22), ((0, 1, 2), .20), ((12,), .13), ((6, 8, 0), .08), ((10,), .03)]
def species():
    q = R.random()
    for k_, w_ in MIX:
        q -= w_
        if q < 0: return k_
    return (6, 7)
def grove(cx, cy, n, aut, rr, big=1.):
    k_ = species(); gold_ = R.random() < aut; m = 0
    if k_ == (10,): n, rr = min(n, 5), 5.
    if k_ in ((10,), (12,)): gold_ = False
    for i in range(n):
        a_ = R.uniform(0, 6.2832); d_ = 0 if i == 0 else rr * math.sqrt(R.random()) * R.uniform(.55, 1.15); q = d_ / max(rr, .1)
        m += plant(cx + d_ * math.cos(a_), cy + d_ * .85 * math.sin(a_), R.choice(k_), big * (R.uniform(1.02, 1.28) if i == 0 else R.uniform(.62, 1.05) * (1.08 - .22 * q)), 1. if gold_ and R.random() < .75 or R.random() < .015 else 0., 5.6 if i == 0 else 4.4)
    for i in range(R.randint(0, 3)):                                      # bushes at its edge
        a_ = R.uniform(0, 6.2832); d_ = rr * R.uniform(.8, 1.35); bush(cx + d_ * math.cos(a_), cy + d_ * math.sin(a_))
    return m
def bush(u, v, s=None): return plant(u, v, 15, 6. * (s or R.uniform(.13, .30)), 0., 1.9)
def park(x0, y0, x1, y1, gap, aut=.14, n=(2, 8), lone=.34, big=1., tries=None):
    C_ = []
    for _ in range(tries or int((x1 - x0) * (y1 - y0) / (gap * gap) * 14)):
        u, v = R.uniform(x0, x1), R.uniform(y0, y1); g_ = gap * R.uniform(.72, 1.35)
        if all((u - a) ** 2 + (v - b) ** 2 > g_ * g_ for a, b in C_) and not no.contains(Point(u, v)): C_.append((u, v)); grove(u, v, 1 if R.random() < lone else R.randint(*n), aut, R.uniform(5.5, 10.5), big)
park(-100, 432, 100, 655, 19, .22, (2, 7)); park(-335, 760, 335, 1040, 20, .20, (2, 9)); park(-440, 325, 440, 376, 15, .08, (3, 9), .2); park(-440, 5, 440, 200, 18, .10, (2, 8))
park(545, 338, 1700, 392, 18, .10, (2, 7)); park(545, 10, 890, 340, 24, .12, (3, 10)); park(912, 20, 1700, 345, 25, .12, (3, 10))
for x in np.arange(545, 1640, 10.5):
    for y in (391, 416, 676.5, 701.5): plant(x, y, 6, R.uniform(.66, .88), 0, 5, True) if not built.buffer(3).contains(Point(x, y)) and not corr.buffer(1.5).contains(Point(x, y)) and not grey.buffer(1).contains(Point(x, y)) and R.random() > .06 else 0
for g in yards: a = g.bounds; park(a[0] + 5, a[1] + 26, a[2] - 5, a[3] - 26, 15, .12, (2, 5), .4, .82); park(a[0], a[1], a[2], a[3], 17, .06, (1, 2), .8, .6)
for _ in range(520):                                                     # loose bushes and flowering shrubs along the walks
    q = R.choice(WAYS)[0]; i = R.randrange(len(q)); L_ = LineString(cat(q, 6)); e_ = L_.interpolate(R.random(), normalized=True); bush(e_.x + R.uniform(-7, 7), e_.y + R.uniform(-7, 7), R.uniform(.09, .2))
# clipped hedges: in the medians, along the promenade, round the emblem
def hedge(L_, w=.9, h=.85, z=H0 + .1):
    g = L_.buffer(w / 2, cap_style=2, join_style=1)
    for q in polys(g): block(q, z, z + h, 17, (1, 1, 1), roof=17, name='mid', solid=True, cu=40)
def cutline(L_, gap_=2.2, piece=(12, 22)):
    d_ = 0.; o_ = []
    while d_ < L_.length - 4: e_ = min(d_ + R.uniform(*piece), L_.length); o_.append(shapely.ops.substring(L_, d_, e_)); d_ = e_ + gap_
    return o_
import shapely.ops
for y in (403., 675.5, 732.5):
    for a_, b_ in ((-526, -386), (-318, -14), (14, 318), (386, 464)): [hedge(q, 1.1 if y < 500 else .9, .8) for q in cutline(LineString([(a_, y), (b_, y)]), 1.6, (18, 34))]
E_ = promI.buffer(1.1).boundary
for q in polys(promI): 
    c_ = np.array(cat([(0, 421), (-6, 470), (6, 530), (-6, 595), (0, 664)], 12)); d_ = np.gradient(c_, axis=0); d_ /= np.hypot(*d_.T)[:, None]; m_ = np.c_[-d_[:, 1], d_[:, 0]]
    for sd in (-18.4, 18.4):
        for h_ in cutline(LineString(c_ + m_ * sd), 3.2, (10, 18)):
            if h_.distance(paving) > .8 and h_.distance(ofoot) > 1.2 and 434 < h_.centroid.y < 650: hedge(h_, .8, .7)
for h_ in cutline(LineString(ell(*R0, 76.5, 64.5).exterior.coords), 5, (9, 16)):
    if h_.distance(unary_union(paths)) > .6 and h_.distance(ofoot) > 1.2: hedge(h_, .8, .75)
for x in range(-540, 520, 28):
    for y in (383.2, 422.8, 663.2, 744.8, 1049.4, 1072.):
        if not in_junction(x + 7, y, 2.): lamp(x + 7, y)
for y in range(436, 655, 22): lamp(-19, y, 4.6), lamp(19, y, 4.6)
for i in range(14): a = i * math.pi / 7 + .2; lamp(78 * math.cos(a), 902 + 66 * math.sin(a), 4.6)
for w, b in orange:
    c = cat(w, 12)
PART = 'things'; exec(open(__file__.replace('gen.py', 'more.py')).read())
