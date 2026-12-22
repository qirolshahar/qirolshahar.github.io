# view.py RUNDIR FRAMES OUT state[,state..] [views]: shaded deformed car, panels coloured; optional structure only
import json, numpy as np, sys, matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
run, fr, out = sys.argv[1:4]; st = [int(s) for s in sys.argv[4].split(',')]; mode = sys.argv[5] if len(sys.argv) > 5 else 'skin'
views = {'front': [(14, -40), (14, 40)], 'side': [(12, -90), (40, -60)], 'top': [(60, -60), (89, -90)], 'back': [(14, -140), (14, 140)]}[sys.argv[6] if len(sys.argv) > 6 else 'front']
M = json.load(open(run + '/Z350_meta.json')); z = np.load(fr, allow_pickle=True); pos = z['pos']; ids = z['id']; ix = np.zeros(ids.max() + 1, int); ix[ids] = np.arange(len(ids))
skin = ['shell', 'bumper', 'wing_l', 'wing_r', 'hood', 'door_l', 'door_r', 'rear', 'screen', 'glass_l', 'glass_r', 'spoiler']
C = {'shell': (.25, .7, .25), 'bumper': (.95, .6, .1), 'wing_l': (.2, .8, .4), 'wing_r': (.2, .8, .4), 'hood': (.35, .35, .38), 'door_l': (.5, .8, .3), 'door_r': (.5, .8, .3), 'rear': (.9, .7, .3), 'screen': (.5, .7, .9), 'glass_l': (.6, .8, 1), 'glass_r': (.6, .8, 1), 'spoiler': (.7, .3, .7)}
eid = 1; E = {}
for k, F in M['faces'].items():
    nq = 0
    for f in F: pass
    E[k] = F
# element numbers follow the deck: quads first, then triangles, part by part
num = {}; e = 1
for k, F in M['faces'].items():
    q = [f for f in F if len(f) == 4]; t = [f for f in F if len(f) == 3]
    num[k] = [(e + i, f) for i, f in enumerate(q)] + [(e + len(q) + i, f) for i, f in enumerate(t)]; e += len(F)
fig = plt.figure(figsize=(9 * len(st), 5.2 * len(views)))
for c, s in enumerate(st):
    P = pos[s]; dead = set(int(i) for i in z['ero'][s]) if len(z['ero']) else set()
    for r, (el, az) in enumerate(views):
        ax = fig.add_subplot(len(views), len(st), r * len(st) + c + 1, projection='3d'); er, ar = np.radians(el), np.radians(az); v = np.array([np.cos(er) * np.cos(ar), np.sin(er), np.cos(er) * np.sin(ar)])
        TT, CC = [], []
        for k, F in num.items():
            if (k in skin) != (mode == 'skin') and not (mode == 'skin' and k.split('_')[0] in ('tyre', 'rim', 'spokes', 'hammer', 'beam', 'engine', 'rail', 'crashbox')): continue
            if mode == 'struct' and k.split('_')[0] in ('hammer',): continue
            col = np.array(C.get(k, {'tyre': (.15, .15, .15), 'rim': (.7, .7, .75), 'spokes': (.8, .8, .5), 'hammer': (.8, .2, .2)}.get(k.split('_')[0], (.5, .5, .6))))
            if mode == 'struct' and k not in C: col = np.array(plt.cm.tab20(abs(hash(k)) % 20)[:3]) if not k.startswith(('tyre', 'rim', 'spokes')) else col
            for i, f in F:
                if i in dead: continue
                q = P[ix[f]]; n = np.cross(q[1] - q[0], q[2] - q[0]); n /= max(1e-12, np.linalg.norm(n)); TT.append(q[:, [0, 2, 1]]); CC.append(np.clip(col * (.25 + .75 * abs(n @ (0.6 * v + np.array([0.2, .55, .1])))), 0, 1))
        ax.add_collection3d(Poly3DCollection(TT, facecolors=CC, lw=0)); ax.view_init(el, az)
        x0 = P[:, 0].mean(); ax.set_xlim(x0 - 2.2, x0 + 2.2); ax.set_ylim(-1.3, 1.3); ax.set_zlim(.1, 1.5); ax.set_box_aspect((4.4, 2.6, 1.4), zoom=1.55); ax.axis('off'); ax.set_title(f't={z["t"][s]*1000:.0f} ms', y=.9)
plt.subplots_adjust(0, 0, 1, 1, 0, 0); plt.savefig(out, dpi=60)
