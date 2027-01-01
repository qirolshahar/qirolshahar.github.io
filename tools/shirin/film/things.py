# what stands along the streets and walks (run inside gen.py, last): benches, bins, signs, bus stops; and life.json for the game
TH = []                                                              # kind, u, v, the way it looks (du, dv), size
def thing(k, u, v, du, dv, s=1.):
    if not built.buffer(.4).contains(Point(u, v)) and not water.buffer(.3).contains(Point(u, v)) and not (k != 'sg' and road.contains(Point(u, v))): TH.append((k, u, v, du, dv, s))
free_ = unary_union([road, water, built, corr])
def benches(pts, off, step, z=None, both=True, lone=.18):
    c = cat(pts, 8); L_ = LineString(c[:, :2]); q = step * .5
    while q < L_.length - 3:
        a, b = L_.interpolate(q), L_.interpolate(q + .5); d = np.array([b.x - a.x, b.y - a.y]) / .5; m = np.array([-d[1], d[0]])
        for sd in ((-1, 1) if both else (1,)):
            p = np.array([a.x, a.y]) + m * sd * off
            if R.random() < lone or free_.buffer(1).contains(Point(p)): continue
            thing('be', *p, *(-m * sd)); (thing('bw', *(p + d * 1.9), *(-m * sd), .8) if R.random() < .45 else None)
        q += step * R.uniform(.8, 1.25)
benches([(0, 428), (-6, 470), (6, 530), (-6, 595), (0, 655)], 15.6, 17); benches([(p[0], p[1]) for p in np.array(ell(*R0, 74.6, 62.6, 24).exterior.coords)], 0., 19, both=False)
for P_, w in WAYS:
    if w >= 5: benches(P_, w / 2 + .6, 34)
for y, dv in ((377.2, 1), (429.2, -1), (657.2, 1), (750.8, -1)):
    for u in np.arange(-515, 470, 46):
        if not in_junction(u, y, 6.) and not abs(u) < 26: thing('be', u + R.uniform(-6, 6), y, 0, dv); thing('bw', u + 9, y, 0, dv, .8)
# signs: where one walks over, before the crossings, the speed, no parking
for q in zeb:
    a, b = np.array(q['a']), np.array(q['b']); d = (b - a) / np.hypot(*(b - a)); m = np.array([-d[1], d[0]])
    if q['lit'] < 0 or q['w'] > 5: [thing('sg_0', *(p + s * d * -.7 + m * s * 2.6), *(m * s)) for p, s in ((a, 1), (b, -1))]
for e in edges:
    P_ = np.array(e['pts']); L_ = LineString(P_); off = e['w'] / 2 + .8
    if L_.length < 90: continue
    for s_, k in ((26., 'sg_4' if e['k'] < 4 else 'sg_14'), (L_.length - 34, 'sg_1' if e['k'] >= 4 else 'sg_2' if e['ph'] < 0 else 'sg_5')):
        a, b = L_.interpolate(s_), L_.interpolate(s_ + .5); d = np.array([b.x - a.x, b.y - a.y]) / .5; r_ = np.array([d[1], -d[0]]); p = np.array([a.x, a.y]) + r_ * off
        if e['n'] != NAME['O'] or k != 'sg_2': thing('sg', p[0], p[1], *(-d)); TH[-1] = (k, *TH[-1][1:])
for u, y, dv in ((-205, 377.6, 1), (170, 377.6, 1), (-170, 428.4, -1), (205, 428.4, -1), (-140, 657.6, 1), (150, 750.4, -1), (430, 377.6, 1), (-440, 428.4, -1)):
    thing('st', u, y + (1.1 if dv > 0 else -1.1), 0, dv); s_ = -1 if dv > 0 else 1; thing('sg_9', u - s_ * 4.5, y + dv * 5.6, -dv * 1. if dv > 0 else 1., 0)
for q in MORE_TH: thing(*q)
out = []
for k, u, v, du, dv, s in TH:
    a = world([(u, v), (u + du, v + dv)]); d = a[1] - a[0]; yaw = math.atan2(-d[0], d[1]) if k == 'st' else math.atan2(d[1], d[0]); out.append([k, round(a[0, 0], 2), round(a[0, 1], 2), round(yaw, 3), s])
lv = H0 - 66.; net = dict(cross=[], edges=[], paths=[], zebras=[])
for n in sorted(nodes.values(), key=lambda n: n['i']): a = world([(n['u'], n['v'])])[0]; net['cross'].append([round(a[0], 2), round(a[1], 2), n['lit'], n['n'], 3])
flat2 = lambda P_: world(P_).round(2).ravel().tolist()
for e in edges: net['edges'].append(dict(a=e['a'], b=e['b'], p=flat2(e['pts']), lo=e['lo'], w=e['w'], k=e['k'], v=e['v'], n=e['n'], o=0, s=0, ph=e['ph'], nx=e['nx'], dead=0, out=0, rev=e['rev'], zb=[x for z in e['zb'] for x in z]))
for z in zeb: a = world([z['a'], z['b']]); net['zebras'].append([*a.ravel().round(2).tolist(), z['lit'], z['ph'], z['c']])
for p in pth: net['paths'].append(dict(p=flat2(p['p']), h=[round(h - 66., 2) for h in p['h']], k=p['k'], l=[x for q in p['l'] for x in q]))
wh = world([(WHEEL[0], WHEEL[1])])[0]; w2 = world([(WHEEL[0] + 1, WHEEL[1])])[0]; tr = world([(0, VY), (1, VY)])
jets = [[*world([(x + dx, y + dy)])[0].round(2).tolist(), h] for x, y, _ in OV for dx, dy in [(6.5 * math.cos(a), 4. * math.sin(a)) for a in np.arange(7) * .8976] for h in (1.15 - 66.,)] + [[*world([(x, y)])[0].round(2).tolist(), H0 - .12 - 66.] for g in ponds[:12] for x, y in [(g.centroid.x, g.centroid.y), (g.centroid.x + 2.2, g.centroid.y + 1), (g.centroid.x - 2, g.centroid.y + 1.2)]]
json.dump(dict(level=lv, net=net, things=out, jets=jets, wheel=[round(wh[0], 2), round(H0 + WHEEL[2] - 66., 2), round(wh[1], 2), *(w2 - wh).round(4).tolist()], line=(tr[1] - tr[0]).round(5).tolist()), open(D + '/life.json', 'w'), separators=(',', ':'), default=float)
import collections
# the net must hang together: from every street one gets to every other and back
def reach(i, f):
    s_ = {i}; q = [i]
    while q:
        for j in f(q.pop()):
            if j not in s_: s_.add(j); q.append(j)
    return s_
bk = collections.defaultdict(list); [bk[j].append(i) for i, e in enumerate(edges) for j in e['nx'][::2]]
print('streets', len(edges), 'reached', len(reach(0, lambda i: edges[i]['nx'][::2]) & reach(0, lambda i: bk[i])), 'zebras', len(zeb), 'walks', len(pth), 'without a link', sum(not p['l'] for p in pth), 'things', collections.Counter(q[0] for q in TH).most_common(12))
