import sys, json
from PIL import Image, ImageDraw
d = json.load(open(sys.argv[1])); N = d['nodes']; W = d['ways']
K = float(sys.argv[3]); X0, Z0, X1, Z1 = map(float, sys.argv[4:8])
im = Image.new('RGB', (int((X1-X0)*K), int((Z1-Z0)*K)), (236, 232, 222)); g = ImageDraw.Draw(im)
P = lambda w: [((N[str(i)][0]-X0)*K, (N[str(i)][1]-Z0)*K) for i in w if str(i) in N]
def area(col, f):
    for w, t in W.values():
        if f(t):
            p = P(w)
            if len(p) > 2: g.polygon(p, fill=col)
area((190, 214, 160), lambda t: t.get('leisure') in ('park', 'garden') or t.get('landuse') in ('grass', 'forest') or t.get('natural') in ('wood', 'grassland'))
area((150, 190, 225), lambda t: t.get('natural') == 'water')
WD = {'primary': 14, 'secondary': 11, 'tertiary': 8, 'residential': 6, 'unclassified': 6, 'living_street': 5, 'pedestrian': 8, 'service': 3.5, 'footway': 1.6}
for w, t in W.values():
    h = t.get('highway')
    if h in WD and t.get('area') != 'yes':
        p = P(w)
        if len(p) > 1: g.line(p, fill=(250, 200, 90) if h == 'primary' else (255, 255, 255) if h != 'footway' else (205, 180, 150), width=max(1, int(WD[h]*K)), joint='curve')
for w, t in W.values():
    if 'building' in t:
        p = P(w)
        if len(p) > 2: g.polygon(p, fill=(60, 130, 190) if t.get('historic') or t['building'] in ('mosque', 'cathedral', 'church') or t.get('tourism') else (150, 120, 100) if 'building:levels' in t else (186, 160, 140))
for v in (range(-3000, 3001, 500)):
    g.line([((v-X0)*K, 0), ((v-X0)*K, im.height)], fill=(200, 60, 60)); g.line([(0, (v-Z0)*K), (im.width, (v-Z0)*K)], fill=(200, 60, 60)); g.text(((v-X0)*K+3, 3), str(v), fill=(200, 0, 0)); g.text((3, (v-Z0)*K+3), str(v), fill=(200, 0, 0))
for w, t in list(W.values()):
    n = t.get('name', '')
    if n and ('building' in t or t.get('highway') in ('primary', 'pedestrian') or t.get('historic') or t.get('leisure') == 'park') and (len(sys.argv) < 9 or any(s in n for s in sys.argv[8].split('|'))):
        p = P(w); q = p[len(p)//2] if p else (0, 0); g.text(q, n.encode('latin1', 'ignore').decode('latin1')[:28], fill=(20, 20, 20))
im.save(sys.argv[2])
