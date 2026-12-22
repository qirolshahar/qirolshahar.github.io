# Render FE states: view_fe.py out.png ANIMFILE... (each becomes one row of 3 views)
import numpy as np, sys, os, subprocess, matplotlib
matplotlib.use('Agg'); import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
OC = os.environ['OC']
files = sys.argv[2:]
views = [(20, 30), (5, 90), (60, 0)]
fig = plt.figure(figsize=(18, 5.2 * len(files)))
L = np.array([0.4, 0.8, 0.45]); L /= np.linalg.norm(L)
for r, f in enumerate(files):
    txt = subprocess.run([os.path.join(OC, 'exec', 'anim_to_vtk_linux64_gf'), f], capture_output=True, text=True).stdout.split('\n')
    t = float(txt[[i for i, l in enumerate(txt) if l.startswith('TIME')][0] + 1])
    i = [k for k, l in enumerate(txt) if l.startswith('POINTS')][0]; n = int(txt[i].split()[1])
    P = np.array(' '.join(txt[i + 1:i + 1 + n]).split(), float).reshape(-1, 3)
    c = [k for k, l in enumerate(txt) if l.startswith('CELLS')][0]; nc = int(txt[c].split()[1])
    cells = [list(map(int, l.split()))[1:] for l in txt[c + 1:c + 1 + nc]]
    k = [k for k, l in enumerate(txt) if l.startswith('SCALARS PART_ID')][0]
    pid = np.array(' '.join(txt[k + 2:k + 2 + nc]).split(), int)
    k = [k for k, l in enumerate(txt) if 'Plastic_Strain' in l][0]
    ep = np.array(' '.join(txt[k + 2:k + 2 + nc]).split(), float)
    polys = [P[cc][:, [0, 2, 1]] for cc in cells]
    nrm = []
    for cc in cells:
        a, b, d = P[cc[0]], P[cc[1]], P[cc[-1]]
        nn = np.cross(b - a, d - a); nrm.append(nn / (np.linalg.norm(nn) + 1e-12))
    s = np.clip(np.abs(np.array(nrm) @ L), 0.2, 1)[:, None]
    base = np.where((pid == 1)[:, None], [[0.15, 0.7, 0.2]], [[0.6, 0.6, 0.65]])
    base = np.where((pid >= 7) & (pid <= 8), 0.3, base) if False else base
    col = base * s
    col[ep > 0.02] = (np.array([0.95, 0.45, 0.1]) * s)[ep > 0.02]
    for v, (el, az) in enumerate(views):
        ax = fig.add_subplot(len(files), 3, r * 3 + v + 1, projection='3d')
        keep = np.isin(pid, [1, 2, 3, 4, 5, 6, 12, 13, 14]) | ((v == 1) & np.isin(pid, [8]))
        if v == 2: keep &= pid != 1
        ax.add_collection3d(Poly3DCollection([polys[q] for q in np.where(keep)[0]], facecolors=col[keep], edgecolor='none'))
        x0 = P[:, 0].max()
        ax.set_xlim(x0 - 1.6, x0 + 0.1); ax.set_ylim(-0.9, 0.9); ax.set_zlim(0.0, 1.1)
        ax.set_box_aspect((1.7, 1.8, 1.1)); ax.view_init(el, az); ax.axis('off')
        ax.set_title(f't={t*1000:.0f} ms' if v == 0 else '')
plt.tight_layout(); plt.savefig(sys.argv[1], dpi=60)
