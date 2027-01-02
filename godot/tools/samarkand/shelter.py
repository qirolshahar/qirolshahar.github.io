# The bus shelter of the city (v164): a steel frame with a cantilever roof, glass at the back and at one end, a lit case
# with the map of the lines at the other, a bench of boards, the timetable and a bin; 7.2 m long, 2.75 m high, as in life.
# x along the kerb, y up, +z to the road. Run with Blender's Python:  python shelter.py OUTDIR FONTDIR
# -> shelter.json (two shapes and the glass: points, normals, colours, pictures' places, triangles) and bekat.png
import bpy, bmesh, json, math, random, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFont
OUT, FONTS = sys.argv[1], sys.argv[2]
STEEL, DARK, ALU = (.40, .425, .45), (.27, .285, .30), (.70, .715, .73)
BLUE, WOOD = (.085, .255, .46), [(.50, .335, .205), (.545, .37, .235), (.46, .305, .19), (.52, .355, .22)]
STONE, STONE2 = (.60, .585, .555), (.50, .49, .465)
PLAIN, SHINY, LAMP, ART = 240, 230, 128, 18
L, H0, H1 = 7.2, 2.62, 2.80                            # the roof: lower at the back

class Shape:
    def __init__(s): s.q = []                          # quads: points, colour, code, uv
    def quad(s, p, c, k=PLAIN, uv=None): s.q.append(([Vector(a) for a in p], c, k, uv or [(0, 0)] * len(p)))
    def box(s, x0, x1, y0, y1, z0, z1, c, k=PLAIN, skip='', f=None):
        f = f or (lambda a: a)
        P = [f((x, y, z)) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        F = {'l': (0, 1, 3, 2), 'r': (4, 6, 7, 5), 'd': (0, 4, 5, 1), 'u': (2, 3, 7, 6), 'b': (0, 2, 6, 4), 'f': (1, 5, 7, 3)}
        for n, i in F.items():
            if n not in skip: s.quad([P[j] for j in i], c, k)
    def rod(s, a, b, r, c, n=8, k=PLAIN, ends=True):
        a, b = Vector(a), Vector(b); d = (b - a).normalized(); u = d.orthogonal().normalized(); v = d.cross(u)
        R = [(u * math.cos(t) + v * math.sin(t)) * r for t in (i * 2 * math.pi / n for i in range(n))]
        for i in range(n): s.quad([a + R[i], a + R[(i + 1) % n], b + R[(i + 1) % n], b + R[i]], c, k)
        if ends:
            s.quad([b + q for q in R], c, k); s.quad([a + q for q in reversed(R)], c, k)

def picture(s, x0, x1, y0, y1, z, uv, k=ART, side=1):   # a picture that looks to +z (side 1) or -z
    u0, v0, u1, v1 = uv
    if side > 0: s.quad([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], (1, 1, 1), k, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)])
    else: s.quad([(x1, y0, z), (x0, y0, z), (x0, y1, z), (x1, y1, z)], (1, 1, 1), k, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)])
def picture_x(s, z0, z1, y0, y1, x, uv, side, k=ART):   # one that looks along the street
    u0, v0, u1, v1 = uv
    P = [(x, y0, z1), (x, y0, z0), (x, y1, z0), (x, y1, z1)] if side > 0 else [(x, y0, z0), (x, y0, z1), (x, y1, z1), (x, y1, z0)]
    s.quad(P, (1, 1, 1), k, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)])

A = 1024
POSTER, TABLE, HEAD, BUS = (0, 0, 512 / A, 768 / A), (512 / A, 0, 832 / A, 480 / A), (0, 800 / A, 768 / A, 896 / A), (832 / A, 0, 1, 192 / A)

def build(fine):
    s = Shape(); g = Shape(); R = random.Random(4)
    roof = lambda z: H0 + (H1 - H0) * (z + .95) / 1.95
    # the base: concrete slabs, edged; it goes down into the ground where the street falls away
    s.box(-L / 2 - .15, L / 2 + .15, -.9, .03, -1.05, .95, STONE2, skip='ud')
    n = 8 if fine else 1; m = 2 if fine else 1; w = (L + .3) / n; d = 2.0 / m; e = .006 if fine else 0
    s.quad([(-L / 2 - .15, .022, .95), (L / 2 + .15, .022, .95), (L / 2 + .15, .022, -1.05), (-L / 2 - .15, .022, -1.05)], tuple(a * .55 for a in STONE2))
    for i in range(n):
        for j in range(m):
            x, z = -L / 2 - .15 + i * w, -1.05 + j * d; t = R.uniform(.93, 1.04)
            s.quad([(x + e, .03, z + d - e), (x + w - e, .03, z + d - e), (x + w - e, .03, z + e), (x + e, .03, z + e)], tuple(a * t for a in STONE))
    # four posts at the back, each with an arm that carries the roof
    X = (-3.42, -1.14, 1.14, 3.42)
    for x in X:
        s.box(x - .05, x + .05, .03, roof(-.72) - .06, -.79, -.67, STEEL)
        if fine:
            s.box(x - .11, x + .11, .03, .045, -.86, -.60, DARK)
            for a in (-.08, .08):
                for b in (-.82, -.64): s.rod((x + a, .045, b), (x + a, .062, b), .013, ALU, 6)
        y0, y1 = roof(-.80), roof(.86)
        P = [(-.80, y0 - .17), (-.67, y0 - .19), (.86, y1 - .085), (.86, y1 - .03), (-.80, y0 - .03)]
        for sx, o in ((x - .035, -1), (x + .035, 1)):
            q = [(sx, y, z) for z, y in P]; s.quad(q if o < 0 else q[::-1], STEEL)
        for i in range(len(P)):
            (z0, h0), (z1, h1) = P[i], P[(i + 1) % len(P)]
            s.quad([(x - .035, h1, z1), (x - .035, h0, z0), (x + .035, h0, z0), (x + .035, h1, z1)], STEEL)
    # the roof: a deck, its edging, the long board with the name over the front
    f = lambda p: (p[0], p[1] + roof(p[2]), p[2])
    s.box(-L / 2, L / 2, -.03, .02, -.95, 1.0, (.74, .75, .755), f=f, skip='')
    for z0, z1, h in ((-.99, -.95, .10), (1.0, 1.05, .0)):
        if h: s.box(-L / 2 - .04, L / 2 + .04, H0 - .06, H0 + .06, z0, z1, STEEL)
    for x0, x1 in ((-L / 2 - .05, -L / 2), (L / 2, L / 2 + .05)): s.box(x0, x1, -.06, .05, -.99, 1.05, STEEL, f=f)
    s.box(-L / 2 - .05, L / 2 + .05, H1 - .13, H1 + .17, 1.0, 1.06, BLUE)
    s.box(-L / 2 - .055, L / 2 + .055, H1 - .145, H1 - .125, .995, 1.066, ALU)
    picture(s, -1.18, 1.18, H1 - .125, H1 + .17, 1.063, HEAD)
    if fine:
        for x in [i * .6 - 3.3 for i in range(12)]: s.box(x - .012, x + .012, -.048, -.03, -.92, .97, (.60, .61, .62), f=f, skip='u')
        for x0, x1 in ((-3.2, -1.35), (-.93, .93), (1.35, 3.2)):
            s.box(x0, x1, -.085, -.05, .24, .33, ALU, f=f); s.box(x0 + .03, x1 - .03, -.090, -.085, .255, .315, (.95, .93, .86), LAMP, skip='ulrbf', f=f)
        s.rod((3.5, H0 - .04, -.90), (3.5, .05, -.90), .035, STEEL, 8)        # the rain pipe
    # the back: three panes in rails, a strip of dots on the glass
    for y0, y1 in ((.22, .28), (2.20, 2.26)): s.box(-3.37, 3.37, y0, y1, -.755, -.705, STEEL)
    for a, b in zip(X[:-1], X[1:]):
        g.quad([(a + .06, .28, -.73), (b - .06, .28, -.73), (b - .06, 2.20, -.73), (a + .06, 2.20, -.73)], (.80, .87, .86), 0, [(a + .06, .28), (b - .06, .28), (b - .06, 2.20), (a + .06, 2.20)])
    # the end to the right: a pane as well
    for y0, y1 in ((.22, .28), (2.20, 2.26)): s.box(3.395, 3.445, y0, y1, -.67, .52, STEEL)
    s.box(3.385, 3.455, .03, 2.30, .50, .57, STEEL)
    g.quad([(3.42, .28, .50), (3.42, .28, -.67), (3.42, 2.20, -.67), (3.42, 2.20, .50)], (.80, .87, .86), 0, [(0, .28), (1.17, .28), (1.17, 2.20), (0, 2.20)])
    # the end to the left: the lit case with the map of the lines, a picture to either side
    s.box(-3.52, -3.32, .30, 2.36, -.60, .76, ALU); s.box(-3.50, -3.34, .03, .30, -.50, .66, DARK)
    if fine: s.box(-3.53, -3.31, 2.36, 2.40, -.62, .78, STEEL)
    for x, o in ((-3.525, -1), (-3.315, 1)): picture_x(s, -.53, .69, .40, 2.26, x, POSTER, o)
    # the bench: boards on steel, with a back
    by, bz = .46, -.42; n = 5 if fine else 1
    for i in range(n):
        w = .42 / n; z = bz - .21 + i * w
        s.box(-1.9, 1.9, by - .035, by, z + (.006 if fine else 0), z + w - (.006 if fine else 0), WOOD[i % 4])
    for i in range(2 if fine else 1):
        y = .66 + i * .12; s.box(-1.9, 1.9, y, y + (.10 if fine else .22), -.665, -.635, WOOD[(i + 2) % 4])
    for x in (-1.6, 0.0, 1.6):
        s.box(x - .03, x + .03, .03, by - .035, bz - .04, bz + .04, DARK); s.box(x - .03, x + .03, by - .075, by - .035, bz - .20, bz + .20, DARK)
        if fine:
            s.box(x - .025, x + .025, by - .05, .90, -.70, -.665, DARK)
    if fine:
        for x in (-.72, .72):                            # arm rests
            s.rod((x, by, bz + .17), (x, by + .20, bz + .17), .016, ALU, 6); s.rod((x, by, bz - .17), (x, by + .20, bz - .17), .016, ALU, 6); s.rod((x, by + .20, bz - .19), (x, by + .20, bz + .19), .018, ALU, 6)
    # the timetable on the back pane
    s.box(2.02, 2.68, 1.00, 1.96, -.70, -.66, ALU); picture(s, 2.05, 2.65, 1.03, 1.93, -.657, TABLE)
    # the bin, outside to the right of the bench
    bx, bq = 2.95, .18
    if fine:
        s.rod((bx, .03, bq), (bx, .09, bq), .17, DARK, 14); s.rod((bx, .12, bq), (bx, .74, bq), .155, (.10, .105, .11), 14)
        for i in range(18):
            t = i * 2 * math.pi / 18; c, q = math.cos(t), math.sin(t); s.rod((bx + c * .185, .10, bq + q * .185), (bx + c * .185, .76, bq + q * .185), .013, STEEL, 4, ends=False)
        for y in (.11, .75): s.rod((bx, y - .015, bq), (bx, y + .015, bq), .20, STEEL, 16)
        s.rod((bx, .765, bq), (bx, .77, bq), .12, (.03, .03, .03), 12)
    else: s.rod((bx, .03, bq), (bx, .77, bq), .19, STEEL, 6)
    return s, g

def shade(s, rays=72):
    # every corner knows how much of the sky it sees: the nooks under the roof and behind the bench are darker
    bm = bmesh.new()
    for p, *_ in s.q:
        try: bm.faces.new([bm.verts.new(a) for a in p])
        except ValueError: pass
    bm.normal_update(); T = BVHTree.FromBMesh(bm); rnd = random.Random(1); D = []
    for i in range(rays):
        a = i * 2.399963; r = math.sqrt((i + .5) / rays); D.append((r * math.cos(a), r * math.sin(a), math.sqrt(1 - r * r)))
    P, N, C, U, I = [], [], [], [], []
    for p, c, k, uv in s.q:
        # long faces in pieces, so that the shade can change along them
        n = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
        cells = [(p, uv)]
        if len(p) == 4 and k not in (ART, LAMP):
            a, b = max(1, round((p[1] - p[0]).length / 1.2)), max(1, round((p[3] - p[0]).length / 1.2))
            if a * b > 1 and FINE:
                q = lambda u, v: (p[0] * (1 - u) + p[1] * u) * (1 - v) + (p[3] * (1 - u) + p[2] * u) * v
                cells = [([q(i / a, j / b), q((i + 1) / a, j / b), q((i + 1) / a, (j + 1) / b), q(i / a, (j + 1) / b)], uv) for i in range(a) for j in range(b)]
        u = n.orthogonal().normalized(); w = n.cross(u)
        for cp, cu in cells:
            mid = sum(cp, Vector()) / len(cp); base = len(P)
            for a, t in zip(cp, cu):
                o = a + (mid - a) * .04 + n * .004; hit = 0
                if k == PLAIN:
                    for x, y, z in D:
                        d = u * x + w * y + n * z
                        if T.ray_cast(o, d, 2.2)[0] is not None or d.y < -.05 and o.y > .03 and o.y / -d.y < .8: hit += 1
                ao = 1 - .62 * (hit / rays)
                P.append([round(v, 4) for v in a]); N.append([round(v, 4) for v in n]); C.append([round(min(1, v * (ao if k == PLAIN else 1)), 4) for v in c] + [k / 255]); U.append([round(v, 5) for v in t])
            for i in range(1, len(cp) - 1): I += [base, base + i + 1, base + i]      # (Godot's front side is clockwise)
    return {'p': sum(P, []), 'n': sum(N, []), 'c': sum(C, []), 'u': sum(U, []), 'i': I}

def art():
    im = Image.new('RGB', (A * 2, A * 2), (20, 60, 110)); d = ImageDraw.Draw(im); F = lambda n, s: ImageFont.truetype(f'{FONTS}/{n}', s * 2)
    R = lambda *b, **k: d.rounded_rectangle([v * 2 for v in b[:4]], b[4] * 2, **k)
    T = lambda x, y, t, f, c, a='lm': d.text((x * 2, y * 2), t, font=f, fill=c, anchor=a)
    SB, XB = 'Rubik-SemiBold.ttf', 'Montserrat-ExtraBold.ttf'
    # the map of the lines
    for y in range(1536): d.line([(0, y), (1023, y)], fill=tuple(int(a + (b - a) * y / 1536) for a, b in zip((246, 248, 250), (222, 231, 238))))
    d.rectangle([0, 0, 1023, 219], fill=(18, 66, 122)); T(28, 42, 'SHAHAR AVTOBUSLARI', F(XB, 27), 'white'); T(28, 80, 'Yo‘nalishlar xaritasi', F(SB, 20), (190, 215, 240))
    col = {'12': (214, 62, 48), '7': (30, 136, 84), '21': (236, 150, 30)}
    ln = {'12': [(60, 190), (150, 190), (230, 270), (230, 400), (330, 500), (455, 500)], '7': [(60, 560), (160, 560), (230, 490), (330, 390), (330, 250), (420, 160)], '21': [(60, 330), (160, 330), (230, 400), (300, 470), (300, 590), (440, 590)]}
    for k, p in ln.items():
        d.line([(a * 2, b * 2) for a, b in p], fill=col[k], width=22, joint='curve')
        for a, b in p: d.ellipse([a * 2 - 11, b * 2 - 11, a * 2 + 11, b * 2 + 11], fill=col[k])
    for a, b, t, s in ((60, 190, 'Vokzal', 'mb'), (150, 190, 'Gagarin', 'mb'), (230, 270, 'Bulvar', 'lm'), (230, 400, 'Amir Temur', 'rb'), (455, 500, 'Registon', 'rb'), (60, 560, 'Shirin', 'mt'), (330, 390, 'Daxbet', 'lm'), (330, 250, 'Siyob', 'lm'), (420, 160, 'Bozor', 'mb'), (60, 330, 'Bog‘ishamol', 'mb'), (300, 590, 'Go‘ri Amir', 'mt'), (440, 590, 'Tog‘ yo‘li', 'rt')):
        d.ellipse([a * 2 - 16, b * 2 - 16, a * 2 + 16, b * 2 + 16], fill='white', outline=(30, 40, 55), width=6)
        ox, oy = {'mb': (0, -14), 'mt': (0, 14), 'lm': (15, 0), 'rb': (-10, -12), 'rt': (0, 14)}[s]; T(max(a + ox, 38 if s[0] == 'm' else 0), b + oy, t, F(SB, 15), (35, 48, 66), s)
    for i, (k, c) in enumerate(col.items()): R(34 + i * 155, 672, 160 + i * 155, 716, 10, fill=c); T(97 + i * 155, 694, f'{k}-avtobus', F(SB, 18), 'white', 'mm')
    T(256, 744, 'Har 8–12 daqiqada', F(SB, 17), (60, 78, 100), 'mm')
    # the timetable
    d.rectangle([1024, 0, 1663, 959], fill=(250, 250, 248)); d.rectangle([1024, 0, 1663, 143], fill=(18, 66, 122)); T(672, 36, 'HARAKAT JADVALI', F(XB, 24), 'white', 'mm')
    for i, (k, c) in enumerate(col.items()):
        y = 92 + i * 128; R(530, y, 814, y + 30, 6, fill=c); T(542, y + 15, f'{k}-yo‘nalish', F(SB, 17), 'white')
        for r in range(4):
            for q in range(5): T(560 + q * 57, y + 46 + r * 19, '%02d:%02d' % divmod(360 + i * 7 + (r * 5 + q) * 47, 60), F(SB, 12), (55, 62, 72), 'mm')
    # the board over the front
    d.rectangle([0, 1600, 1535, 1791], fill=(22, 65, 117)); R(28, 811, 102, 885, 12, fill='white')
    def bus(x, y, s, c, b):
        R(x, y, x + 46 * s, y + 42 * s, 7 * s, fill=c); R(x + 5 * s, y + 7 * s, x + 41 * s, y + 23 * s, 3 * s, fill=b); R(x + 5 * s, y + 40 * s, x + 13 * s, y + 50 * s, 2 * s, fill=c); R(x + 33 * s, y + 40 * s, x + 41 * s, y + 50 * s, 2 * s, fill=c)
        for q in (9, 37): d.ellipse([(x + q * s - 3 * s) * 2, (y + 32 * s - 3 * s) * 2, (x + q * s + 3 * s) * 2, (y + 32 * s + 3 * s) * 2], fill=b)
    bus(43, 822, .95, (22, 65, 117), 'white'); T(440, 848, 'AVTOBUS BEKATI', F(XB, 52), 'white', 'mm')
    R(834, 2, 1022, 190, 20, fill=(22, 65, 117)); R(848, 16, 1008, 176, 12, fill='white'); bus(876, 34, 2.25, (22, 65, 117), 'white')
    im.resize((A, A), Image.LANCZOS).save(OUT + '/bekat.png')

art(); res = {}
for lod in (0, 1):
    FINE = lod == 0; s, g = build(FINE); res[str(lod)] = shade(s, 72 if FINE else 40)
    if lod == 0: res['glass'] = shade(g, 1)
    print('shape', lod, 'triangles', len(res[str(lod)]['i']) // 3)
json.dump(res, open(OUT + '/shelter.json', 'w'))
