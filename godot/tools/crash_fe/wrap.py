# Closed outer shell of the whole 350Z (no wheels): every visible mesh is sampled into voxels, gaps up to
# ~2*CLOSE are bridged, the outside is flooded, and the boundary of the outside is meshed, pulled onto the
# real surface and remeshed. Each triangle carries the panel group of the visible mesh next to it.
import numpy as np, trimesh, sys, json, pymeshlab
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
from groups import group_of
src, out = sys.argv[1], sys.argv[2]
VOX, CLOSE = 0.010, 0.030
sc = trimesh.load(src, force='scene')
P, G, NRM = [], [], []
rng = np.random.default_rng(1)
for name in sc.graph.nodes_geometry:
    if name.startswith('W_'): continue
    T, g = sc.graph[name]; m = sc.geometry[g].copy(); m.apply_transform(T)
    grp = group_of(name)
    if grp is None: continue
    n = int(m.area / (0.005 ** 2)) + 200
    p, f = trimesh.sample.sample_surface(m, n, seed=1)
    P.append(p); G.append(np.full(len(p), grp)); NRM.append(m.face_normals[f])
P = np.vstack(P); G = np.concatenate(G)
lo = P.min(0) - 0.12; dim = np.ceil((P.max(0) + 0.12 - lo) / VOX).astype(int)
occ = np.zeros(dim, bool); ijk = ((P - lo) / VOX).astype(int); occ[tuple(ijk.T)] = True
print('voxels', dim, 'points', len(P))
dist = ndi.distance_transform_edt(~occ) * VOX
lab, n = ndi.label(dist > CLOSE)
outside = lab == lab[0, 0, 0]
d_out = ndi.distance_transform_edt(~outside) * VOX          # how deep below the closed surface
solid = d_out > CLOSE - 0.004
# keep one body
lab, n = ndi.label(solid); sizes = ndi.sum(solid, lab, range(1, n + 1)); solid = lab == 1 + int(np.argmax(sizes))
solid = ndi.binary_fill_holes(solid)
fld = ndi.gaussian_filter(solid.astype(np.float32), 0.9)
from skimage import measure
v, f, _, _ = measure.marching_cubes(fld, 0.5)
v = v * VOX + lo + VOX / 2
S = trimesh.Trimesh(v, f[:, ::-1], process=True)
if S.volume < 0: S.invert()
print('wrap raw', len(S.faces), 'watertight', S.is_watertight, 'volume', round(S.volume, 2))
ms = pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(S.vertices, S.faces))
ms.apply_coord_taubin_smoothing(stepsmoothnum=6)
ms.meshing_isotropic_explicit_remeshing(targetlen=pymeshlab.PureValue(0.012), iterations=4, featuredeg=50)
m = ms.current_mesh(); S = trimesh.Trimesh(m.vertex_matrix(), m.face_matrix(), process=True)
tree = cKDTree(P)
d, i = tree.query(S.vertices)
S.vertices = np.where((d < 0.022)[:, None], S.vertices + 0.85 * (P[i] - S.vertices), S.vertices)
trimesh.smoothing.filter_taubin(S, iterations=3)
S.export(out + '_wrap.ply'); np.savez_compressed(out + '_pts.npz', p=P[::3].astype(np.float32), g=G[::3])
print('wrap', len(S.faces), 'area', round(S.area, 2), 'bounds', S.bounds.round(3).tolist())
