# Shirin's streets as cars and people use them (run inside gen.py, after the shapes of the plan are known): lanes, crossings with their
# lights and zebras, what is painted on the asphalt, pavements and park walks; written to net.json for RoadNet
HV = {'A': (403., 19., 1.9, 3), 'M': (704., 27., 12.9, 3), 'N': (1060.5, 10.5, .2, 2), 'X': (1215., 9., .2, 2)}   # avenue: its middle, metres to the kerb, where the first lane starts, lanes a side
FULL = {'A': 19., 'M': 40., 'N': 10.5, 'X': 9.}
WALKS = {'A': (25.3, 25.3), 'M': (43.7, 43.7), 'N': (15., 17.5), 'X': (14., 14.)}                                 # how far from the middle people walk: south, north
SV = {'W': (-548., 7., .2, 1), 'L': (-352., 10., .2, 2), 'R': (352., 10., .2, 2), 'E': (526.5, 7.5, .2, 1)}
NAME = {'A': 'Sohil shoh koʻchasi', 'M': 'Shirin shoh koʻchasi', 'N': 'Bogʻ koʻchasi', 'X': 'Shimoliy koʻcha', 'W': 'Gʻarbiy koʻcha', 'L': 'Chinorlar koʻchasi', 'R': 'Lolazor koʻchasi', 'E': 'Sharqiy koʻcha', 'O': 'Halqa yoʻl'}
PW = 3.5; nodes = {}; edges = []; zeb = []; pth = []
def node(k, u, v, lit, n): nodes[k] = dict(i=len(nodes), u=u, v=v, lit=lit, n=n); return k
def lanes_of(a, n): return [a + PW * (i + .5) for i in range(n)]
def edge(a, b, pts, off, width, rank, speed, name, phase, zz=()):
    edges.append(dict(a=nodes[a]['i'], b=nodes[b]['i'], pts=[tuple(map(float, p)) for p in pts], lo=off, w=width, k=rank, v=speed, n=name, ph=phase, zb=list(zz))); return len(edges) - 1
def pair(a, b, pts, off, width, rank, speed, name, pa, pb, za=None, zb_=None):
    """both ways of a street; za, zb_: the zebra just after leaving a / b"""
    i = edge(a, b, pts, off, width, rank, speed, name, pb, [(3., za)] if za is not None else []); j = edge(b, a, pts[::-1], off, width, rank, speed, name, pa, [(3., zb_)] if zb_ is not None else [])
    edges[i]['rev'] = j; edges[j]['rev'] = i; return i, j
def zebra(p, q, node_, phase, wide=4.):
    zeb.append(dict(a=p, b=q, lit=nodes[node_]['i'] if nodes[node_]['lit'] else -1, ph=phase, c=nodes[node_]['i'], w=wide)); return len(zeb) - 1
def path(pts, rank=2, z=None, w=3.):
    pts = [tuple(map(float, p[:2])) for p in pts]; pth.append(dict(p=pts, h=list(map(float, z)) if z is not None else [H0 + .14] * len(pts), k=rank, l=[], w=w)); return len(pth) - 1
def link(p, at, q, at2, z=-1, first=True): pth[p]['l'].append((round(at, 2), q, round(at2, 2), 0, z, 0 if first else 1))
# ---- crossings
CX = {}                                                               # (street, avenue) -> what the arms need
for s, (x, hs, s0, sn) in SV.items():
    for a, (y, hk, a0, an) in HV.items():
        if s == 'E' and a == 'A': continue
        node(s + a, x, y, 1 if not (s == 'W' and a == 'X') else 0, 4); CX[s + a] = (x, y, hs, FULL[a])
for a in ('A', 'M', 'N'): node('0' + a, 0., HV[a][0], 1, 2)
node('Q1', 505., 404., 1, 3)
def ends(n, side):                                                    # where a street's piece ends at a crossing, and where one leaves it
    x, y, hs, ha = CX[n]; return dict(w=(x - hs, x - hs - 6.9), e=(x + hs, x + hs + 6.9), s=(y - ha, y - ha - 6.9), n=(y + ha, y + ha + 6.9))[side]
paint4, paint5, paint2 = [], [], []
def stripes_u(x, y0, y1, w=4.):                                       # a zebra one walks north-south over an avenue: bars along the avenue
    for q in np.arange(y0 + .35, y1 - .4, 1.0): paint4.append(box(x - w / 2, q, x + w / 2, q + .5))
def stripes_v(y, x0, x1, w=4.):
    for q in np.arange(x0 + .35, x1 - .4, 1.0): paint4.append(box(q, y - w / 2, q + .5, y + w / 2))
corner = {}
AVX = {a: [k for k in (('W', 'L', '0', 'R', 'E') if a != 'A' else ('W', 'L', '0', 'R'))] for a in HV}; AVX['X'] = ['W', 'L', 'R', 'E']
zarm = {}
for n, (x, y, hs, ha) in CX.items():
    s, a = n; n4 = nodes[n]['i']
    arms = dict(w=s != 'W', e=not (s == 'E'), s=not (a == 'A' or (s == 'E' and a == 'M')), n=a != 'X')
    if s == 'E' and a == 'M': arms['e'] = True; arms['s'] = True       # the ring comes in from there
    cx, cy = hs + 3.5, WALKS[a]
    for q, (i, j) in dict(sw=(-1, 0), se=(1, 0), nw=(-1, 1), ne=(1, 1)).items(): corner[n + q] = (x + i * cx, y + (cy[1] if j else -cy[0]))
    med_ = {'A': (1.6,), 'M': (12.,)}.get(a)
    for q in 'we':
        if not arms[q] or (n == 'EM'): continue
        X = x + (-1 if q == 'w' else 1) * (hs + 3.5); lo, hi = ('sw', 'nw') if q == 'w' else ('se', 'ne')
        if med_:
            m = med_[0]; z1 = zebra((X, y - ha), (X, y - m), n, 0); z2 = zebra((X, y + m), (X, y + ha), n, 0); stripes_u(X, y - ha, y - m); stripes_u(X, y + m, y + ha); zarm[n + q] = (z1, z2, X, m, n + lo, n + hi)
        else: z1 = zebra((X, y - ha), (X, y + ha), n, 0); stripes_u(X, y - ha, y + ha); zarm[n + q] = (z1, None, X, 0, n + lo, n + hi)
    for q in 'sn':
        if not arms[q] or (n == 'EM' and q == 's'): continue
        Y = y + (-1 if q == 's' else 1) * (ha + 3.5); z1 = zebra((x - hs, Y), (x + hs, Y), n, 1); stripes_v(Y, x - hs, x + hs); zarm[n + q] = (z1, None, Y, 0, n + ('sw' if q == 's' else 'nw'), n + ('se' if q == 's' else 'ne'))
for a in ('A', 'M', 'N'):                                             # the park's axis walks over the avenues
    n = '0' + a; y = HV[a][0]; ha = FULL[a]; corner[n + 's'] = (0., y - WALKS[a][0]); corner[n + 'n'] = (0., y + WALKS[a][1]); m = {'A': 1.6, 'M': 12., 'N': 0}[a]
    if m: z1 = zebra((0., y - ha), (0., y - m), n, 0, 8.); z2 = zebra((0., y + m), (0., y + ha), n, 0, 8.); stripes_u(0, y - ha, y - m, 8); stripes_u(0, y + m, y + ha, 8); zarm[n] = (z1, z2, 0., m, n + 's', n + 'n')
    else: z1 = zebra((0., y - ha), (0., y + ha), n, 0, 8.); stripes_u(0, y - ha, y + ha, 8); zarm[n] = (z1, None, 0., 0, n + 's', n + 'n')
# ---- the streets between them
def zfirst(n, q): z = zarm.get(n + q); return None if z is None else z[0]
for a, L_ in AVX.items():
    y, hk, a0, an = HV[a]; off = lanes_of(a0, an); wd = hk * 2; vmax = {'A': 14., 'M': 15., 'N': 11., 'X': 11.}[a]; rk = {'A': 4, 'M': 4, 'N': 3, 'X': 3}[a]
    for p, q in zip(L_[:-1], L_[1:]):
        out_, in_ = (4.5, 7.4)
        xa, ea = (out_, in_) if p == '0' else ends(p + a, 'e'); xb, eb = (-out_, -in_) if q == '0' else ends(q + a, 'w')
        if q == 'E' and a == 'M': xb, eb = 478., 472.
        # the piece to the east starts right behind the crossing at p (its zebra on it) and ends before the next; the one to the west the other way round
        i = edge(p + a, q + a, [(xa, y), (eb, y)], off, wd, rk, vmax, NAME[a], 0, [(3.5, zfirst(p + a, 'e'))] if p != '0' and zfirst(p + a, 'e') is not None else [])
        j = edge(q + a, p + a, [(xb, y), (ea, y)], off, wd, rk, vmax, NAME[a], 0, [(3.5, zfirst(q + a, 'w'))] if q != '0' and zfirst(q + a, 'w') is not None else []); edges[i]['rev'] = j; edges[j]['rev'] = i
for s, (x, hs, s0, sn) in SV.items():
    A_ = ['A', 'M', 'N', 'X'] if s != 'E' else ['M', 'N', 'X']; off = lanes_of(s0, sn)
    for p, q in zip(A_[:-1], A_[1:]):
        ya, ea = ends(s + p, 'n'); yb, eb = ends(s + q, 's')
        i = edge(s + p, s + q, [(x, ya), (x, eb)], off, hs * 2, 3 if s in 'LR' else 2, 12., NAME[s], 1, [(3.5, zfirst(s + p, 'n'))] if zfirst(s + p, 'n') is not None else [])
        j = edge(s + q, s + p, [(x, yb), (x, ea)], off, hs * 2, 3 if s in 'LR' else 2, 12., NAME[s], 1, [(3.5, zfirst(s + q, 's'))] if zfirst(s + q, 's') is not None else []); edges[i]['rev'] = j; edges[j]['rev'] = i
# the ring: from the avenue by the river round the eastern quarters and back to the metro avenue, and its short western side
ro = [1.95, 5.45]; pair('RA', 'Q1', [(369., 403.), (470., 403.)], lanes_of(1.9, 3), 38., 4, 14., NAME['A'], 0, 0)
pair('Q1', 'EM', [(493., 436.), (493., 652.)], ro, 15., 3, 13., NAME['O'], 1, 1)
RL = np.array(RD['loop']); k0 = int(np.argmin(np.hypot(RL[:, 0] - 530, RL[:, 1] - 404))); RL = np.roll(RL, -k0, 0); RL = RL[::-1] if RL[5, 0] < RL[0, 0] else RL
k1 = next(i for i in range(len(RL)) if RL[i, 0] < 545 and RL[i, 1] > 600); ring_ = RL[:k1 + 1]; ring_[0] = (530., 404.); m_ = 9; cuts = np.linspace(0, len(ring_) - 1, m_ + 1).astype(int)
for i in range(1, m_): node('O%d' % i, *ring_[cuts[i]], 0, 2)
nm = ['Q1'] + ['O%d' % i for i in range(1, m_)] + ['EM']
for i in range(m_): pair(nm[i], nm[i + 1], ring_[cuts[i]:cuts[i + 1] + 1][::1], ro, 15., 3, 14., NAME['O'], 0 if i == 0 else -1, 0 if i == m_ - 1 else -1)
# what follows what: straight on, left, right; no turning back
def dirv(e, end): p = np.array(e['pts']); d = p[-1] - p[-2] if end else p[1] - p[0]; return d / np.hypot(*d)
for i, e in enumerate(edges):
    e['nx'] = []
    for j, f in enumerate(edges):
        if f['a'] == e['b'] and j != e.get('rev'):
            d0, d1 = dirv(e, 1), dirv(f, 0); ang = math.atan2(-(d0[0] * d1[1] - d0[1] * d1[0]), d0 @ d1)            # + right
            if abs(ang) < 2.4: e['nx'] += [j, round(ang, 3)]
    if not e['nx']: print('ends', NAME, e['n'], e['pts'][-1])
# ---- pavements: along the avenues between the corners
def along(p, pt): return LineString(pth[p]['p']).project(Point(pt))
def join_ends(p, q, pt): link(p, along(p, pt), q, along(q, pt)); link(q, along(q, pt), p, along(p, pt))
at_corner = {}
def walk(c0, c1, extra=(), rank=2):
    p = path([corner[c0], *extra, corner[c1]], rank); at_corner.setdefault(c0, []).append(p); at_corner.setdefault(c1, []).append(p); return p
for a, L_ in AVX.items():
    for p, q in zip(L_[:-1], L_[1:]):
        if q == 'E' and a == 'M': continue
        for d in 'sn': walk(p + a + (d if p == '0' else d + 'e'), q + a + (d if q == '0' else d + 'w'), rank=2)
    if a == 'A': [walk(n + 'A' + 'sw', n + 'A' + 'se') for n in 'WLR']
    if a == 'X': [walk(n + 'Xnw', n + 'Xne') for n in 'LR']
for d in 'sn': corner['Q1' + d] = (478., 403. + (-25.3 if d == 's' else 25.3)); walk('RA' + d + 'e', 'Q1' + d)
for s in 'WLRE':
    A_ = ['A', 'M', 'N', 'X'] if s != 'E' else ['M', 'N', 'X']
    for p, q in zip(A_[:-1], A_[1:]):
        for d in ('w', 'e'):
            if s == 'E' and d == 'e': continue
            walk(s + p + 'n' + d, s + q + 's' + d)
for c, L_ in at_corner.items():
    for i in range(len(L_)):
        for j in range(i): join_ends(L_[i], L_[j], corner[c])
for k_, (z1, z2, X, m, lo, hi) in zarm.items():                      # over the zebras, with a rest on the island in the middle
    P_, Q_ = at_corner.get(lo, []), at_corner.get(hi, [])
    if not P_ or not Q_: continue
    p, q = P_[0], Q_[0]
    if z2 is None: link(p, along(p, corner[lo]), q, along(q, corner[hi]), z1, True); link(q, along(q, corner[hi]), p, along(p, corner[lo]), z1, False)
    else:
        y = nodes[k_[:2]]['v']; r = path([(X, y - m + .3), (X, y + m - .3)], 1); L = 2 * m - .6
        link(p, along(p, corner[lo]), r, 0., z1, True); link(r, 0., p, along(p, corner[lo]), z1, False); link(r, L, q, along(q, corner[hi]), z2, True); link(q, along(q, corner[hi]), r, L, z2, False)
# ---- the parks: every walk of the plan, three lines side by side where the promenade is wide, the coral walk up on its legs
first_park = len(pth); parkw = []
def pwalk(pts, w=4., rank=3, z=None, n=8):
    c = cat(pts, n)
    if len(pts[0]) == 3: return path(c[:, :2], rank, H0 + c[:, 2] + .13, w)
    return path(c, rank, z, w)
for o in (-10., -3.5, 3.5, 10.): parkw.append(pwalk([(o, 424), (7 + o, 470), (-7 + o, 530), (7 + o, 595), (o, 659)], 5.))
for o in (-3., 3.): parkw.append(pwalk([(o, 326), (4 + o, 352), (o, 380)], 5.)); parkw.append(pwalk([(o, 748), (o, 800), (o, 838)], 5.)); parkw.append(pwalk([(o, 966), (o, 1010), (o, 1047)], 5.))
for P_, w in WAYS: parkw.append(pwalk(P_, w, 3 if w >= 6 else 2))
rg = ell(*R0, 68.5, 56.5, 40).exterior.coords; parkw.append(path(rg, 3)); rg2 = ell(*R0, 46, 35.5, 40).exterior.coords; parkw.append(path(rg2, 2))
for w, b in orange:
    for o in (-b * .27, b * .27):
        c = cat(w, 10); d = np.gradient(c[:, :2], axis=0); d /= np.maximum(np.hypot(*d.T), 1e-6)[:, None]; parkw.append(path(c[:, :2] + np.c_[-d[:, 1], d[:, 0]] * o, 3, H0 + c[:, 2] + .13))
LS = {p: LineString(pth[p]['p']) for p in range(len(pth)) if len(pth[p]['p']) > 1 and pth[p]['k'] > 1}
def zat(p, s): c = np.array(pth[p]['p']); D_ = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]; return float(np.interp(s, D_, pth[p]['h']))
for p in parkw:                                                       # ends run into the next walk; walks that cross meet
    for q in LS:
        if q == p or (q in parkw and q < p and False): continue
        hit = LS[p].intersection(LS[q]); pts = [(g.x, g.y) for g in (getattr(hit, 'geoms', [hit])) if g.geom_type == 'Point'][:4]
        for e in (0, -1):
            c = pth[p]['p'][e]
            if not any(math.hypot(c[0] - a, c[1] - b) < 10 for a, b in pts) and LS[q].distance(Point(c)) < 11: pts.append(c)
        for c in pts:
            s, t = LS[p].project(Point(c)), LS[q].project(Point(c))
            if abs(zat(p, s) - zat(q, t)) < .7: link(p, s, q, t); (link(q, t, p, s) if q not in parkw else None)
# ---- on the asphalt
def dash(x0, x1, y, w=.12, a=3., b=6., k=4):
    for x in np.arange(x0, x1 - a, a + b): (paint4 if k == 4 else paint5).append(box(x, y - w / 2, x + a, y + w / 2))
def dashv(y0, y1, x, w=.12, a=3., b=6., k=4):
    for y in np.arange(y0, y1 - a, a + b): (paint4 if k == 4 else paint5).append(box(x - w / 2, y, x + w / 2, y + a))
def bar_(x0, y0, x1, y1, k=4): (paint4 if k == 4 else paint5).append(box(min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)))
def arrow(u, v, du, dv, kind='s'):                                    # 5 m long, points where the lane goes: s straight, r, l, sr, sl
    A = []; A.append(Polygon([(-.09, -2.2), (.09, -2.2), (.09, 1.0), (-.09, 1.0)]))
    if 's' in kind: A.append(Polygon([(-.38, 1.0), (.38, 1.0), (0, 2.5)]))
    for q, sg in (('r', 1), ('l', -1)):
        if q in kind: A += [Polygon([(0, -.6), (0, -.2), (sg * .8, .5), (sg * .8, .1)]), Polygon([(sg * .7, -.2), (sg * .7, .9), (sg * 1.45, .35)])]
    g = unary_union([a.buffer(0) for a in A]); L = math.hypot(du, dv); du /= L; dv /= L; paint4.append(AF.translate(AF.affine_transform(g, [dv, du, -du, dv, 0, 0]), u, v))
seg_ = {a: [] for a in HV}
for a, L_ in AVX.items():
    y, hk, a0, an = HV[a]
    for p, q in zip(L_[:-1], L_[1:]): seg_[a].append((5.0 if p == '0' else ends(p + a, 'e')[0] + 6., (-5.0 if q == '0' else ends(q + a, 'w')[0] - 6.) if not (q == 'E' and a == 'M') else 474.))
seg_['A'].append((368., 474.))
for a, S_ in seg_.items():
    y, hk, a0, an = HV[a]
    for x0, x1 in S_:
        for sd in (-1, 1):
            for i in range(1, an): dash(x0, x1, y + sd * (a0 + PW * i))
            for x in (x0, x1): (bar_(x + (.2 if x == x0 else -.2) - .2, y + sd * a0, x + (.2 if x == x0 else -.2) + .2, y + sd * (a0 + PW * an)) if (sd < 0) == (x == x1) else None)      # the line one stops at
            if a in 'AM':
                e0, e1 = a0 + PW * an, a0 - .28; bar_(x0, y + sd * e0 - .08, x1, y + sd * e0 + .08); bar_(x0, y + sd * e1 - .07, x1, y + sd * e1 + .07, 5)
                for x in np.arange(x0 + 25, x1 - 20, 60): arrow(x, y + sd * (e0 + (hk - e0) / 2 - (.9 if a == 'A' else 0)), 1 if sd < 0 else -1, 0, 's') if a == 'M' else None
            xs = x1 - 9 if sd < 0 else x0 + 9
            for i in range(an): arrow(xs, y + sd * (a0 + PW * (i + .5)), 1 if sd < 0 else -1, 0, 'sl' if i == 0 and an > 2 else 'sr' if i == an - 1 else 's') if x1 - x0 > 40 else None
            if a in 'NX': bar_(x0, y + sd * .16 - .06, x1, y + sd * .16 + .06, 5); bar_(x0, y + sd * (.2 + 7.), x1, y + sd * (.2 + 7.) + .1)
        if a == 'M':                                                  # the service streets by the houses
            for sd in (-1, 1): dash(x0, x1, y + sd * 36.6, .1, 2., 3.)
for s, (x, hs, s0, sn) in SV.items():
    A_ = ['A', 'M', 'N', 'X'] if s != 'E' else ['M', 'N', 'X']
    for p, q in zip(A_[:-1], A_[1:]):
        y0, y1 = ends(s + p, 'n')[0] + 6., ends(s + q, 's')[0] - 6.
        for sd in (-1, 1):
            bar_(x + sd * .16 - .06, y0, x + sd * .16 + .06, y1, 5); bar_(x + sd * (.2 + PW * sn) - .05, y0, x + sd * (.2 + PW * sn) + .05, y1)
            if sn == 2: dashv(y0, y1, x + sd * (.2 + PW))
            yy = y1 - .2 if sd > 0 else y0 + .2; bar_(x + sd * .2, yy - .2, x + sd * (.2 + PW * sn), yy + .2)
            for i in range(sn): arrow(x + sd * (.2 + PW * (i + .5)), y1 - 9 if sd > 0 else y0 + 9, 0, 1 if sd > 0 else -1, 'sl' if i == 0 else 'sr')
lines += [(4, g) for g in paint4] + [(5, g) for g in paint5]
def in_junction(u, v, more=9.):
    return any(abs(u - x) < hs + more and abs(v - y) < ha + more for x, y, hs, ha in list(CX.values()) + [(0., HV[a][0], 4., FULL[a]) for a in 'AMN'] + [(500., 404., 22., 24.), (505., 704., 34., 46.)])
