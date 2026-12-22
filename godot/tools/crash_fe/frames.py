# Radioss animation states -> npz: node positions, deleted elements and plastic strain of the shells, per state.
import numpy as np, sys, glob, gzip, os, subprocess, json
run, out = sys.argv[1], sys.argv[2]; OC = os.environ['OC']
files = sorted({f[:-3] if f.endswith('.gz') else f for f in glob.glob(run + '/Z350A[0-9][0-9][0-9]*')})
T, POS, ERO, EPS, EID, ID = [], [], [], [], None, None
for f in files:
    tmp = f
    if not os.path.exists(f):
        with gzip.open(f + '.gz') as g, open(f, 'wb') as o: o.write(g.read())
    L = subprocess.run([OC + '/exec/anim_to_vtk_linux64_gf', f], capture_output=True, text=True).stdout.split('\n')
    if os.path.exists(f + '.gz'): os.remove(f)
    at = lambda s: next((i for i, l in enumerate(L) if l.startswith(s)), None)
    t = float(L[at('TIME') + 1]); i = at('POINTS'); n = int(L[i].split()[1])
    P = np.fromstring(' '.join(L[i + 1:i + 1 + n]), sep=' ').reshape(-1, 3)
    if ID is None: k = at('SCALARS NODE_ID'); ID = np.fromstring(' '.join(L[k + 2:k + 2 + n]), sep=' ').astype(int); print([l for l in L if l.startswith('SCALARS')])
    k = at('SCALARS EROSION'); ke = at('SCALARS ELEMENT_ID'); nc = int(L[at('CELLS')].split()[1])
    if k and ke:
        er = np.fromstring(' '.join(L[k + 2:k + 2 + nc]), sep=' ').astype(int); ei = np.fromstring(' '.join(L[ke + 2:ke + 2 + nc]), sep=' ').astype(int); ERO.append(ei[er == 0] if (er == 1).sum() > (er == 0).sum() else ei[er == 1])
    kp = at('SCALARS 2DELEM_Plastic_Strain')
    if kp and ke:
        ei = np.fromstring(' '.join(L[ke + 2:ke + 2 + nc]), sep=' ').astype(int); ep = np.fromstring(' '.join(L[kp + 2:kp + 2 + nc]), sep=' ')
        if EID is None: EID = ei
        EPS.append(ep.astype(np.float32))
    T.append(t); POS.append(P.astype(np.float32))
o = np.argsort(ID); np.savez_compressed(out, t=np.array(T), id=ID[o], pos=np.array(POS)[:, o], ero=np.array(ERO, dtype=object), eid=EID, eps=np.array(EPS))
print('plastic strain', None if EID is None else (len(EID), np.round([np.percentile(e, 99) for e in EPS][::4], 3)))
print('states', len(T), 'nodes', len(ID), 't', T[0], T[-1], 'deleted elements', [len(e) for e in ERO][::4])
