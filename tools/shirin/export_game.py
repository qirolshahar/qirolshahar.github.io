# Shirin v3 -> the game: static chunks (big / small), prototypes for instances, a collision soup and boxes, all in the
# Blender scene's own frame (glTF +Y up gives the game's axes: x east, y up, z south). Placed in the game at (OX, Y0, OZ).
import bpy, bmesh, math, sys, json, numpy as np, mathutils, collections, os
sys.path.insert(0, '/home/user/sc')
from frames import *
import frames as _F
OUT = sys.argv[-1]
os.makedirs(OUT, exist_ok=True)
OX, OZ = 342.8, -6769.3
road = json.load(open('/home/user/sc/out/road.json'))
RL_ = np.array(road['spur']['line']).reshape(-1, 3)[:road['ground_end'], [0, 2]]
RLB = np.c_[RL_[:, 0] - OX, OZ - RL_[:, 1]][::4]            # my road on the ground, in Blender east/north
from scipy.spatial import cKDTree
RT = cKDTree(RLB)
_RS_ = np.array(road['spur']['line']).reshape(-1, 3)[road['ground_end']:, [0, 2]]
RS = cKDTree(np.c_[_RS_[:, 0] - OX, OZ - _RS_[:, 1]][::2])       # the road on from the cloverleaf: no wall stands on it
bpy.ops.wm.open_mainfile(filepath='/home/user/sc/shirin_v4.blend')
sc = bpy.context.scene
m37_px = [(410, -100), (410, 55), (560, 175), (625, 250), (640, 300), (645, 400), (660, 548), (668, 640), (700, 760), (760, 950)]
M37 = np.array([px(*p) for p in m37_px])
def near_m37_south(x, y):
    s, t = to_st(x, y)
    if t > bank_lo(s) - 40: return False
    for a, b in zip(M37[:-1], M37[1:]):
        ab = b - a; u = np.clip(np.dot([x, y] - a, ab) / np.dot(ab, ab), 0, 1)
        if np.hypot(*(a + ab * u - [x, y])) < 16: return True
    return False
CROP_N = -2950.0
def dead_xy(x, y, mat=''):
    if y < CROP_N: return True
    if mat in ('yol_halqa', 'dala'): return True
    if mat == 'Asphalt' or mat == 'yol4':
        if near_m37_south(x, y): return True
    return False
for o in list(bpy.data.objects):
    if o.type in ('CAMERA', 'LIGHT'): bpy.data.objects.remove(o)
bpy.context.view_layer.update()
# ---------------- materials of v2 that were node trees: plain colours for glTF
COL = {'beton_och': (0.78, 0.77, 0.74), 'metall': (0.55, 0.56, 0.58), 'poʻlat_oq': (0.88, 0.89, 0.9), 'tom': (0.36, 0.37, 0.38),
       'chiroq': (1.0, 0.86, 0.6), 'qurilish_karkas': (0.62, 0.6, 0.57), 'qora_metall': (0.07, 0.07, 0.08), 'gumbaz_moviy': (0.1, 0.33, 0.66),
       'shagal': (0.52, 0.49, 0.44), 'kran_sariq': (0.92, 0.7, 0.1), 'maydon': (0.76, 0.73, 0.67), 'suv_qoradaryo': (0.09, 0.22, 0.23),
       'quruq_yer': (0.47, 0.41, 0.31), 'qirgoq_beton': (0.68, 0.67, 0.63), 'gisht': (0.6, 0.36, 0.26), 'tennis_moviy': (0.15, 0.36, 0.62),
       'sim': (0.92, 0.92, 0.92), 'tilla_naqsh': (0.86, 0.66, 0.26), 'beton': (0.6, 0.59, 0.56), 'stadion_yashil': (0.21, 0.45, 0.2),
       'qum': (0.8, 0.72, 0.55), 'yuguruvchi_yol': (0.66, 0.26, 0.2), 'poyezd': (0.86, 0.87, 0.88), 'poyezd_oyna': (0.08, 0.12, 0.16),
       'oyna_yashil': (0.18, 0.33, 0.28), 'tom_qizil': (0.6, 0.2, 0.15), 'oyna_tilla': (0.72, 0.55, 0.2), 'uchish': (0.27, 0.27, 0.28),
       'tom_tunuka': (0.62, 0.63, 0.64), 'tom_yashil': (0.2, 0.42, 0.3), 'devor_uy': (0.78, 0.7, 0.58), 'barg': (0.2, 0.4, 0.13),
       'barg_qizil': (0.6, 0.2, 0.1), 'barg_sariq': (0.75, 0.6, 0.15), 'barg_terak': (0.24, 0.42, 0.15), 'tana': (0.3, 0.22, 0.16),
       'mashina': (0.6, 0.6, 0.62), 'dala': (0.4, 0.45, 0.25)}
for nm, c in COL.items():
    m = bpy.data.materials.get(nm)
    if not m: continue
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfPrincipled')
    b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = 0.05 if nm == 'suv_qoradaryo' else 0.8
    if nm in ('metall', 'tilla_naqsh', 'oyna_tilla'): b.inputs['Metallic'].default_value = 0.8; b.inputs['Roughness'].default_value = 0.35
    if nm == 'chiroq': b.inputs['Emission Color'].default_value = (1, 0.86, 0.6, 1); b.inputs['Emission Strength'].default_value = 0.4
    nt.links.new(b.outputs[0], out.inputs[0])
# ---------------- instances: v2 collection empties and V14 linked duplicates -> list; prototypes kept apart
protos = {}
inst = collections.defaultdict(list)
extra_soup = []
SMALL_RANGE = 380.0
def add_inst(key, mesh_objs, M):
    p = M.translation
    if key in ('v2_mashina', 'v2_avtobus'): return              # (the game has its own traffic)
    s_, t_ = to_st(p.x, p.y)
    if abs(s_) < 17 and BT0 - 10 < t_ < BT1 + 10: return       # nothing stands on the bridge deck
    if p.y < CROP_N: return
    if RT.query([p.x, p.y])[0] < 28: return               # nothing stands on my road
    inst[key].append([round(v, 3) for row in (M.to_3x3()) for v in row] + [round(p.x, 2), round(p.y, 2), round(p.z, 2)])
    protos.setdefault(key, mesh_objs)
for o in list(bpy.data.objects):
    if o.type == 'EMPTY' and o.instance_type == 'COLLECTION' and o.instance_collection:
        c = o.instance_collection
        add_inst('v2_' + c.name, [(x.data, x.matrix_world.copy(), list(x.data.materials)) for x in c.all_objects if x.type == 'MESH'], o.matrix_world.copy())
        bpy.data.objects.remove(o)
tiles_ = [o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith(('tile_', 'tsm_'))]
tile_mesh_by_key = {}
for o in tiles_:
    key = o.data.name.split('.')[0]
    tile_mesh_by_key[key] = o.data
    M = o.matrix_world.copy()
    inst[key].append([round(v, 4) for row in (M.to_3x3()) for v in row] + [round(M.translation.x, 2), round(M.translation.y, 2), round(M.translation.z, 2)])
for o in tiles_: bpy.data.objects.remove(o)
shared = [o for o in bpy.data.objects if o.type == 'MESH' and o.data.users > 1 and o.users_collection and o.users_collection[0].name in ('chatgpt_v14', 'tiles', 'plinth', 'skyline')]
def skey(o): return ('tsm_' if o.data.name.startswith('pcar') else 'v14_') + o.data.name
for o in shared:
    add_inst(skey(o), None, o.matrix_world.copy())
mesh_by_key = {}
for o in shared:
    mesh_by_key.setdefault(skey(o), o.data)
for o in shared: bpy.data.objects.remove(o)
print('instances', {k: len(v) for k, v in inst.items()})
# ---------------- static: trim, then sort into chunks and into big/small
SMALLN = ('V1', '13 |', '02.10', '04 | Planting', '03 | Workout', '02 | Court', '01 | Football')
SMALLM = {'chiroq', 'qora_metall', 'kran_sariq', 'mashina', 'sim'}
CH = 400.0
groups = collections.defaultdict(list)        # (kind, ci, cj) -> [objects]
for o in [o for o in bpy.data.objects if o.type == 'MESH']:
    if o.data.users > 1:
        o.data = o.data.copy()
    bm = bmesh.new(); bm.from_mesh(o.data); M = o.matrix_world
    mats = [m.name if m else '' for m in o.data.materials]
    dead = [f for f in bm.faces if dead_xy(*(M @ f.calc_center_median()).xy, mats[f.material_index] if f.material_index < len(mats) else '')]
    bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(o.data); bm.free()
    if not o.data.polygons:
        bpy.data.objects.remove(o); continue
    o.data.transform(M); o.matrix_world = mathutils.Matrix()
    small = o.name.startswith(SMALLN) or (o.name in SMALLM)
    # split big merged meshes by chunk
    bm = bmesh.new(); bm.from_mesh(o.data)
    cells = collections.defaultdict(list)
    for f in bm.faces:
        c = f.calc_center_median(); cells[(int(math.floor(c.x / CH)), int(math.floor(c.y / CH)))].append(f.index)
    bm.free()
    for k, idx in cells.items():
        groups[('small' if small else 'big',) + k].append((o, set(idx)))
# build one object per group
for o in list(bpy.data.objects): o.select_set(False)
built = []
for key, parts in groups.items():
    bm_all = bmesh.new()
    me = bpy.data.meshes.new('_'.join(map(str, key)))
    mats = []
    for o, idx in parts:
        b = bmesh.new(); b.from_mesh(o.data)
        dead = [f for f in b.faces if f.index not in idx]; bmesh.ops.delete(b, geom=dead, context='FACES')
        tmp = bpy.data.meshes.new('t'); b.to_mesh(tmp); b.free()
        remap = []
        for m in o.data.materials:
            if m not in mats: mats.append(m)
            remap.append(mats.index(m))
        for p in tmp.polygons: p.material_index = remap[p.material_index] if p.material_index < len(remap) else 0
        tmp_o = bpy.data.objects.new('t', tmp)
        b2 = bmesh.new(); b2.from_mesh(tmp)
        # (uv layers by name: the active one is copied)
        bm_all.from_mesh(tmp)
        bpy.data.objects.remove(tmp_o); bpy.data.meshes.remove(tmp); b2.free()
    bm_all.to_mesh(me); bm_all.free()
    for m in mats: me.materials.append(m)
    ob = bpy.data.objects.new(me.name, me); sc.collection.objects.link(ob); built.append(ob)
for o in [o for o in bpy.data.objects if o not in built]: bpy.data.objects.remove(o)
# ---------------- collision: walkable faces (low or on the bridge and ramps), and building walls of v2; V14 buildings as boxes
soup = []
for o in built:
    if o.name.startswith('small'): continue
    me = o.data; me.calc_loop_triangles()
    mats = [m.name if m else '' for m in me.materials]
    for t in me.loop_triangles:
        n = t.normal; mname = mats[t.material_index] if t.material_index < len(mats) else ''
        if mname in ('suv_qoradaryo', 'Lagoon', 'Water', 'sim'): continue
        c = t.center
        if c.z < 1.0 and RT.query([c.x, c.y])[0] < 16 and RT.query([c.x, c.y])[1] < len(RLB) - 12:
            continue                                   # (my road is there: no kerb of the model's own under it)
        if n.z > 0.55 and (c.z < Z + 3.5 or mname in ('yol4', 'yol2', 'yol6', 'trotuar', 'trotuar_qizil', 'beton_och', 'Paving', 'Asphalt')):
            soup.append([tuple(me.vertices[i].co) for i in t.vertices])
        elif abs(n.z) < 0.3 and c.z < Z + 6 and t.area > 2.0 and min(me.vertices[i].co.z for i in t.vertices) < Z + 1.5 and RS.query([c.x, c.y])[0] > 8.0 and (mname.startswith(('fasad', 'Housing', 'Smoke', 'Ice', 'Navy', 'Champagne', 'Porcelain', 'qirgoq', 'Limestone', 'Warm', 'Pearl')) ):
            soup.append([tuple(me.vertices[i].co) for i in t.vertices])
a = np.array(soup, np.float32)               # Blender (e, n, z) -> game local (e, z, -n)
g = np.stack([a[..., 0], a[..., 2], -a[..., 1]], -1).astype(np.float32)
SOLID_G = g
for ob in built:
    bpy.context.view_layer.objects.active = ob
    if ob.name.startswith('small'):
        d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = 0.5
    else:
        d = ob.modifiers.new('p', 'DECIMATE'); d.decimate_type = 'DISSOLVE'; d.angle_limit = math.radians(1.0); d.delimit = {'MATERIAL', 'UV'}
        d2 = ob.modifiers.new('d', 'DECIMATE'); d2.ratio = 0.7
    for md in list(ob.modifiers):
        ob.select_set(True); bpy.ops.object.modifier_apply(modifier=md.name); ob.select_set(False)
print('chunks', len(built), 'tris', sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in built))

json.dump({'inst': inst}, open(OUT + '/inst.json', 'w'), separators=(',', ':'))
# ---------------- glTF of the chunks
# in two files (the big pieces, the small things), each under GitHub's 100 MB a file
for part, pick in (('shirin.glb', lambda o: not o.name.startswith('small')), ('shirin_small.glb', lambda o: o.name.startswith('small'))):
    for o in list(bpy.data.objects): o.select_set(False)
    for o in built:
        if pick(o): o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT + '/' + part, export_format='GLB', use_selection=True, export_apply=False, export_yup=True,
                              export_image_format='JPEG', export_jpeg_quality=85, export_cameras=False, export_lights=False)
# ---------------- far copies of the big chunks (seen past 450 m): a tenth of the triangles
for o in list(bpy.data.objects): o.select_set(False)
far = []
for o in built:
    if not o.name.startswith('big'): continue
    c = o.copy(); c.data = o.data.copy(); c.name = 'far_' + o.name; sc.collection.objects.link(c)
    bpy.context.view_layer.objects.active = c
    d = c.modifiers.new('d', 'DECIMATE'); d.ratio = 0.12
    c.select_set(True); bpy.ops.object.modifier_apply(modifier='d'); c.select_set(False)
    far.append(c)
for c in far: c.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT + '/shirin_far.glb', export_format='GLB', use_selection=True, export_yup=True,
                          export_image_format='JPEG', export_jpeg_quality=85, export_cameras=False, export_lights=False)
print('far tris', sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in far))
# ---------------- prototypes: one object each, decimated, at the origin
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
pro = []
for key, me0 in tile_mesh_by_key.items():
    protos[key] = 'TILE'
for key, objs in protos.items():
    if objs == 'TILE':
        me = tile_mesh_by_key[key].copy()
    elif objs is None:
        me = mesh_by_key[key].copy()
    else:
        bm = bmesh.new()
        mats = []
        for xd, xm, xmats in objs:
            tmp = xd.copy(); tmp.transform(xm)
            remap = []
            for m in xmats:
                if m not in mats: mats.append(m)
                remap.append(mats.index(m))
            for p in tmp.polygons: p.material_index = remap[p.material_index] if p.material_index < len(remap) else 0
            bm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
        me = bpy.data.meshes.new(key); bm.to_mesh(me); bm.free()
        for m in mats: me.materials.append(m)
    ob = bpy.data.objects.new(key, me); sc.collection.objects.link(ob)
    nt = sum(len(p.vertices) - 2 for p in me.polygons)
    if objs == 'TILE' and key.startswith('tsm_'):
        # the quarter's own small things (playgrounds, benches, lamps, slides): kept fine, seen near only
        bpy.context.view_layer.objects.active = ob
        d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = 0.55
        ob.select_set(True); bpy.ops.object.modifier_apply(modifier='d'); ob.select_set(False)
    elif objs == 'TILE':
        bpy.context.view_layer.objects.active = ob
        d = ob.modifiers.new('p', 'DECIMATE'); d.decimate_type = 'DISSOLVE'; d.angle_limit = math.radians(1.0); d.delimit = {'MATERIAL', 'UV'}
        ob.select_set(True); bpy.ops.object.modifier_apply(modifier='p')
        d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = 0.45
        bpy.ops.object.modifier_apply(modifier='d'); ob.select_set(False)
        # walkable ground of the quarter, once for each copy
        me2 = ob.data; me2.calc_loop_triangles()
        loc = [[tuple(me2.vertices[i].co) for i in t.vertices] for t in me2.loop_triangles if t.normal.z > 0.55 and t.center.z < Z + 3.5 and t.area > 1.0]
        loc = np.array(loc, np.float32)
        fo = ob.copy(); fo.data = ob.data.copy(); fo.name = key + '_far'; sc.collection.objects.link(fo)
        bpy.context.view_layer.objects.active = fo
        d = fo.modifiers.new('d', 'DECIMATE'); d.ratio = 0.12
        fo.select_set(True); bpy.ops.object.modifier_apply(modifier='d'); fo.select_set(False)
        pro.append(fo)
        print('far tile', key, len(fo.data.polygons))
        for tr in inst[key]:
            Mx = np.array(tr[:9], np.float32).reshape(3, 3); T_ = np.array(tr[9:12], np.float32)
            wv = loc @ Mx.T + T_
            extra_soup.append(np.stack([wv[..., 0], wv[..., 2], -wv[..., 1]], -1))
    elif nt > 300 and 'pcar' not in key:
        d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = max((560.0 if key.startswith('v14_Chinor') else 220.0) / nt, 0.02)
        bpy.context.view_layer.objects.active = ob; ob.select_set(True)
        bpy.ops.object.modifier_apply(modifier='d'); ob.select_set(False)
    print('proto', key, nt, '->', sum(len(p.vertices) - 2 for p in ob.data.polygons), len(inst[key]))
    pro.append(ob)
for o in pro: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT + '/protos.glb', export_format='GLB', use_selection=True, export_yup=True,
                          export_image_format='JPEG', export_jpeg_quality=85)
allg = np.concatenate([SOLID_G] + extra_soup, 0).astype(np.float32)
# over the road on from the cloverleaf (loop, bridge, Shirin's street) nothing low may stand: posts, barrier tops,
# kerbs of the model's own would stop the car where the drawn road runs clear
_RS3 = np.array(road['spur']['line']).reshape(-1, 3)[road['ground_end']:]
_RL = np.c_[_RS3[:, 0] - OX, _RS3[:, 1] - road['y0'], _RS3[:, 2] - OZ]          # game local (x, y, z)
_T = cKDTree(_RL[:, [0, 2]])
_c = allg.mean(1); _dd, _ii = _T.query(_c[:, [0, 2]])
_lo = allg[:, :, 1].min(1) - _RL[_ii, 1]
_bad = (_dd < 7.5) & (_lo > 0.25) & (_lo < 4.5)
print('cleared over the road', int(_bad.sum()))
allg = allg[~_bad]
allg.tofile(OUT + '/solid.dat')
print('collision tris', len(allg))
json.dump({'inst': inst}, open(OUT + '/inst.json', 'w'), separators=(',', ':'))
print('EXPORTED')
