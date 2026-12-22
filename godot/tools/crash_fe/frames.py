# Reads the Radioss animation states (Z350A###.gz) into one npz: node positions per state, the
# time, and the crush depth (how far the rigid body behind the dash has travelled into the front).
import numpy as np, sys, glob, gzip, os, subprocess, json, re
run, out = sys.argv[1], sys.argv[2]
OC = os.environ['OC']
files = sorted(glob.glob(os.path.join(run, 'Z350A[0-9][0-9][0-9].gz')) + glob.glob(os.path.join(run, 'Z350A[0-9][0-9][0-9]')))
files = sorted({f[:-3] if f.endswith('.gz') else f for f in files})
T, POS, ID = [], [], None
for f in files:
    if not os.path.exists(f):
        with gzip.open(f + '.gz') as g, open(f, 'wb') as o: o.write(g.read())
    txt = subprocess.run([os.path.join(OC, 'exec', 'anim_to_vtk_linux64_gf'), f], capture_output=True, text=True).stdout
    lines = txt.split('\n')
    t = float(lines[[i for i, l in enumerate(lines) if l.startswith('TIME')][0] + 1])
    i = [k for k, l in enumerate(lines) if l.startswith('POINTS')][0]
    n = int(lines[i].split()[1])
    P = np.array(' '.join(lines[i + 1:i + 1 + n]).split(), float).reshape(-1, 3)
    if ID is None:
        k = [k for k, l in enumerate(lines) if l.startswith('SCALARS NODE_ID')][0]
        ID = np.array(' '.join(lines[k + 2:k + 2 + n]).split(), int)
    T.append(t); POS.append(P.astype(np.float32))
    os.remove(f) if os.path.exists(f + '.gz') else None
POS = np.array(POS); T = np.array(T)
meta = json.load(open(os.path.join(run, 'Z350_meta.json')))
order = np.argsort(ID); ID = ID[order]; POS = POS[:, order]
np.savez_compressed(out, t=T, id=ID, pos=POS, xw=meta['xw'], cab=meta['cab'])
print('states', len(T), 'nodes', len(ID), 't', T[0], '->', T[-1])
