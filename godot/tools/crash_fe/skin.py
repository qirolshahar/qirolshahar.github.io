# Finite-element skin of the whole car from the closed wrap: only the outer layer (what can be seen from
# level or above), remeshed coarse, then finer inside the case's focus zone. Panels are cut apart.
import numpy as np, trimesh, sys, pymeshlab
from scipy.spatial import cKDTree
case, out = sys.argv[1], sys.argv[2]
FINE = {'front': 0.018, 'side': 0.020, 'press': 0.023, 'drop': 0.024, 'tail': 0.019, 'flank': 0.024, 'ctrl': 0.020}[case]
BASE = {'front': 0.036, 'side': 0.034, 'press': 0.034, 'drop': 0.034, 'tail': 0.036, 'flank': 0.036, 'ctrl': 0.022}[case]
import os
if not os.path.exists('outer.ply'):
    S = trimesh.load('car_wrap.ply', process=False)
    rng = np.random.default_rng(2)
    D = rng.normal(size=(60, 3)); D[:, 1] = np.abs(D[:, 1]) * 0.75 - 0.05; D /= np.linalg.norm(D, axis=1)[:, None]
    c, n = S.triangles_center, S.face_normals
    vis = np.zeros(len(c), np.float32)
    for d in D:
        f = (n @ d) > 0.05
        o = c[f] + n[f] * 0.003
        vis[np.flatnonzero(f)[~S.ray.intersects_any(o, np.repeat(d[None], len(o), 0))]] += 1
    vis /= len(D)
    # smooth the exposure over neighbours, keep the well exposed sheet
    A = S.face_adjacency
    for _ in range(25):
        s = vis.copy(); w = np.ones_like(vis)
        np.add.at(s, A[:, 0], vis[A[:, 1]]); np.add.at(s, A[:, 1], vis[A[:, 0]])
        np.add.at(w, A[:, 0], 1); np.add.at(w, A[:, 1], 1); vis = s / w
    keep = vis > 0.17
    O = trimesh.Trimesh(S.vertices, S.faces[keep], process=False); O.remove_unreferenced_vertices()
    cc = [c for c in O.split(only_watertight=False, repair=False) if c.area > 0.04]
    print('outer parts', [round(c.area, 2) for c in sorted(cc, key=lambda c: -c.area)][:12])
    O = trimesh.util.concatenate(cc); O.export('outer.ply')
O = trimesh.load('outer.ply', process=False)
ms = pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(O.vertices, O.faces))
ms.apply_coord_taubin_smoothing(stepsmoothnum=8)
ms.meshing_isotropic_explicit_remeshing(targetlen=pymeshlab.PureValue(BASE), iterations=8, featuredeg=60)
cond = {'front': '(x0>0.62)||(x1>0.62)||(x2>0.62)', 'side': '((z0<-0.30)&&(x0>-1.25)&&(x0<1.05))', 'press': '(y0>0.60)', 'drop': '((x0>0.4)&&(x0<1.9))||(y0<0.45)', 'tail': '(x0<-1.0)||(x1<-1.0)||(x2<-1.0)', 'flank': '(z0<-0.50)', 'ctrl': '(x0>0.62)'}[case]
ms.compute_selection_by_condition_per_face(condselect=cond)
ms.meshing_isotropic_explicit_remeshing(targetlen=pymeshlab.PureValue(FINE), iterations=6, featuredeg=60, selectedonly=True)
ms.set_selection_none() if hasattr(ms, 'set_selection_none') else None
ms.meshing_merge_close_vertices(threshold=pymeshlab.PureValue(FINE * 0.4))
ms.meshing_remove_null_faces(); ms.meshing_repair_non_manifold_edges(); ms.meshing_remove_unreferenced_vertices()
m = ms.current_mesh(); S = trimesh.Trimesh(m.vertex_matrix(), m.face_matrix(), process=True)
z = np.load('car_pts.npz'); g = z['g'][cKDTree(z['p']).query(S.triangles_center)[1]]
A = S.face_adjacency
for _ in range(6):   # majority vote removes stray triangles at the panel gaps
    cnt = np.zeros((len(g), 13)); np.add.at(cnt, (A[:, 0], g[A[:, 1]]), 1); np.add.at(cnt, (A[:, 1], g[A[:, 0]]), 1); cnt[np.arange(len(g)), g] += 1.5; g = cnt.argmax(1)
g[(g == 12) & (S.triangles_center[:, 0] > -1.8)] = 0
# glass stays bonded to its frame; the other panels get their own edge nodes, pulled 3 mm inwards
bond = np.array([0, 1, 2, 3, 4, 5, 6, 7, 0, 5, 6, 0, 12])[g]
V, F = [], S.faces.copy(); n0 = 0
for p in np.unique(bond):
    f = np.flatnonzero(bond == p); u, inv = np.unique(S.faces[f], return_inverse=True)
    v = S.vertices[u].copy(); F[f] = inv.reshape(-1, 3) + n0
    V.append(v); n0 += len(v)
V = np.vstack(V)
T = trimesh.Trimesh(V, F, process=False)
own = {}
ref = cKDTree(S.vertices)
same = ref.query(V)[1]; cnt = np.bincount(same, minlength=len(S.vertices)); edge = np.flatnonzero(cnt[same] > 1)
C = np.zeros_like(V); w = np.zeros(len(V)); 
for k in range(3): np.add.at(C, F[:, k], T.triangles_center); np.add.at(w, F[:, k], 1)
C /= np.maximum(w, 1)[:, None]; d = C[edge] - V[edge]; V[edge] += d / np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None] * 0.0035
T = trimesh.Trimesh(V, F, process=False)
e = np.linalg.norm(T.triangles[:, [1, 2, 0]] - T.triangles, axis=2); q = 2 * T.area_faces / np.maximum(e.max(1), 1e-9) ** 2
ok = q > 0.10
np.savez_compressed(out, v=V, f=F[ok], g=g[ok], bond=bond[ok])
print(case, 'tris', int(ok.sum()), 'nodes', len(V), 'slivers', int((~ok).sum()), 'area', round(T.area, 2), 'edge min', round(e.min(), 4), 'groups', np.bincount(g[ok]).tolist())
trimesh.Trimesh(V, F[ok], process=False).export(out.replace('.npz', '.ply'))
