# Outer skin of the 350Z front as one connected shell: rays from outside toward a point
# in the footwell, first hit = visible surface. Then an isotropic remesh to FE size.
import trimesh, numpy as np, sys, pymeshlab
src, out, h = sys.argv[1], sys.argv[2], float(sys.argv[3])
sc = trimesh.load(src, force='scene')
V, F = [], []; n0 = 0
for name in sc.graph.nodes_geometry:
    if name.startswith('W_'): continue
    T, g = sc.graph[name]; m = sc.geometry[g]
    v = trimesh.transform_points(m.vertices, T)
    keep = (v[m.faces][:, :, 0].max(1) > 0.55)
    V.append(v); F.append(m.faces[keep] + n0); n0 += len(v)
M = trimesh.Trimesh(np.vstack(V), np.vstack(F), process=False)
C = np.array([0.70, 0.50, 0.0])
na, nb = 520, 640
A = np.radians(np.linspace(-62, 76, na)); B = np.radians(np.linspace(-84, 84, nb))
a, b = np.meshgrid(A, B, indexing='ij')
d = np.stack([np.ones_like(a), np.tan(a), np.tan(b)], -1); d /= np.linalg.norm(d, axis=-1, keepdims=True)
d = d.reshape(-1, 3)
org = C + d * 6.0
loc, ri, ti = M.ray.intersects_location(org, -d, multiple_hits=False)
P = np.full((na * nb, 3), np.nan); P[ri] = loc
P = P.reshape(na, nb, 3)
r = np.linalg.norm(P - C, axis=-1)
ok = np.isfinite(r) & (P[..., 1] > 0.17) & (P[..., 0] > 0.78)
# a jump in radius between neighbours is an opening (arch, grille): cut there
quads = []
idx = np.arange(na * nb).reshape(na, nb)
for i in range(na - 1):
    for j in range(nb - 1):
        q = (idx[i, j], idx[i + 1, j], idx[i + 1, j + 1], idx[i, j + 1])
        if not (ok[i, j] and ok[i + 1, j] and ok[i + 1, j + 1] and ok[i, j + 1]): continue
        rr = (r[i, j], r[i + 1, j], r[i + 1, j + 1], r[i, j + 1])
        if max(rr) - min(rr) > 0.035: continue
        quads.append(q)
quads = np.array(quads)
tris = np.vstack([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
S = trimesh.Trimesh(P.reshape(-1, 3), tris, process=True)
S.remove_unreferenced_vertices()
cc = S.split(only_watertight=False, repair=False)
cc = sorted(cc, key=lambda c: -c.area)
print('components', [round(c.area, 3) for c in cc[:6]])
S = cc[0]
ms = pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(S.vertices, S.faces))
ms.meshing_isotropic_explicit_remeshing(targetlen=pymeshlab.PureValue(h), iterations=8, featuredeg=60)
ms.meshing_merge_close_vertices(threshold=pymeshlab.PureValue(h*0.35))
ms.meshing_remove_null_faces(); ms.meshing_remove_unreferenced_vertices()
ms.meshing_repair_non_manifold_edges()
m = ms.current_mesh()
S = trimesh.Trimesh(m.vertex_matrix(), m.face_matrix(), process=True)
# outward normals (away from C)
c = S.triangles_center; n = S.face_normals
if np.mean(np.sum((c - C) * n, 1)) < 0: S.invert()
S.export(out)
e = S.edges_unique_length
print('skin tris', len(S.faces), 'nodes', len(S.vertices), 'edge mean/min', round(e.mean(), 4), round(e.min(), 4), 'area', round(S.area, 2))
print('bounds', np.round(S.bounds, 3))
