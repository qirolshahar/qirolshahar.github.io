# Shirin v3: ChatGPT's V14 core (design kept) set on the real Qoradaryo bank, inside my map-accurate v2 (river, bridge, junctions)
import bpy, bmesh, math, sys, numpy as np, mathutils
sys.path.insert(0, '/home/user/sc')
from frames import *
V2 = '/mnt/project-files/qirol-shahar/shirin-massivi/shirin_massivi.blend'
V14 = '/home/user/cg/v14.blend'
AX, AY, T_EDGE = -205.0, -167.0, 240.0          # V14 axis street x, V14 south road y -> s=0, t=T_EDGE
def v14_to_st(x, y): return x - AX, y - AY + T_EDGE
def st_to_v14(s, t): return s + AX, t - T_EDGE + AY
def inside_keep_v14(x, y):
    return (-632 <= x <= 600 and -176 <= y <= 197) or (-178 <= x <= 178 and -236 <= y <= -170)
def in_corr_st(s, t, m=0.0): return abs(s) < 18 + m and BT0 - 6 < t < BT1 + 3
def foot_st(s, t, e=8.0):
    x, y = st_to_v14(s, t)
    for dx, dy in ((0, 0), (e, 0), (-e, 0), (0, e), (0, -e)):
        if inside_keep_v14(x + dx, y + dy): return True
    return False
def wing_st(s, t): return abs(s) < 360 and 140 < t < 265 and not in_corr_st(s, t)
S0, S1 = -1720.0, 2365.0
def northbank_st(s, t): return S0 - 160 < s < S1 + 160 and t > bank_hi(s) + 12 and not in_corr_st(s, t)

bpy.ops.wm.open_mainfile(filepath=V2)
sc = bpy.context.scene
# ---------------- v2: clear the core's footprint and the north junction
KEEPMATS = {'suv_qoradaryo', 'dala'}
def kill_v2(s, t, mat):
    if mat in KEEPMATS: return False
    if in_corr_st(s, t): return False
    return foot_st(s, t) or wing_st(s, t) or northbank_st(s, t)
nk = 0
for o in list(bpy.data.objects):
    if o.type != 'MESH': continue
    if o.data.users > 1 or o.parent or o.instance_type != 'NONE' or len(o.data.polygons) < 4 and o.name not in bpy.data.materials:
        # instance: by origin
        p = o.matrix_world.translation; s, t = to_st(p.x, p.y)
        if (foot_st(s, t, 4) or wing_st(s, t) or northbank_st(s, t)) and not in_corr_st(s, t):
            bpy.data.objects.remove(o); nk += 1
        continue
    bm = bmesh.new(); bm.from_mesh(o.data)
    mats = [m.name if m else '' for m in o.data.materials]
    M = o.matrix_world
    dead = []
    for f in bm.faces:
        c = M @ f.calc_center_median(); s, t = to_st(c.x, c.y)
        if kill_v2(s, t, mats[f.material_index] if f.material_index < len(mats) else ''): dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(o.data); bm.free()
print('v2 instances removed', nk)
# instanced collections (nusxalar etc.) as empties
for o in list(bpy.data.objects):
    if o.type == 'EMPTY' and o.instance_type == 'COLLECTION':
        p = o.matrix_world.translation; s, t = to_st(p.x, p.y)
        if (foot_st(s, t, 4) or wing_st(s, t) or northbank_st(s, t)) and not in_corr_st(s, t): bpy.data.objects.remove(o); nk += 1
print('v2 instances removed', nk)

# ---------------- V14: append, trim, move onto the real bank
with bpy.data.libraries.load(V14, link=False) as (src, dst):
    dst.objects = list(src.objects)
col = bpy.data.collections.new('chatgpt_v14'); sc.collection.children.link(col)
DROP = ('ZarafshonRiver', '19 | Dala')
new = [o for o in dst.objects if o]
for o in new: col.objects.link(o)
rot = mathutils.Matrix.Rotation(ANG, 4, 'Z')
o0 = w(-AX * 1.0 + AX + 0.0, 0)  # placeholder
# world = w(s, t): x_w = s*CA - t*SA, y_w = s*SA + t*CA ; s = x - AX, t = y - AY + T_EDGE
T = mathutils.Matrix.Translation((0, 0, Z)) @ rot @ mathutils.Matrix.Translation((-AX, -AY + T_EDGE, 0))
roots = [o for o in new if o.parent is None]
for o in roots: o.matrix_basis = T @ o.matrix_basis
bpy.context.view_layer.update()
dead_o = 0
for o in list(new):
    if any(o.name.startswith(d) for d in DROP):
        bpy.data.objects.remove(o); continue
    if o.type != 'MESH': continue
    p = o.matrix_world.translation; s, t = to_st(p.x, p.y); x, y = st_to_v14(s, t)
    shared = o.data.users > 1
    if shared or len(o.data.polygons) < 3000 and o.name.startswith(('Chinor', 'V1')):
        if not inside_keep_v14(x, y) or in_corr_st(s, t, 4):
            bpy.data.objects.remove(o); dead_o += 1
        continue
    bm = bmesh.new(); bm.from_mesh(o.data); M = o.matrix_world
    dead = []
    for f in bm.faces:
        c = M @ f.calc_center_median(); s, t = to_st(c.x, c.y); x, y = st_to_v14(s, t)
        if not inside_keep_v14(x, y): dead.append(f)
        elif in_corr_st(s, t, 2) and c.z > Z + 0.3: dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(o.data); bm.free()
    if len(o.data.polygons) == 0: bpy.data.objects.remove(o)
print('V14 objects removed', dead_o)
# lagoon water down to the river's level, with a quay wall round it
WATERM = ('Lagoon', 'Water')
wall_bm = bmesh.new()
for o in [o for o in col.objects if o.type == 'MESH' and o.data.users == 1]:
    idx = [i for i, m in enumerate(o.data.materials) if m and m.name.split('.')[0] in WATERM]
    if not idx: continue
    bm = bmesh.new(); bm.from_mesh(o.data); M = o.matrix_world; Mi = M.inverted()
    wf = [f for f in bm.faces if f.material_index in idx]
    if not wf: bm.free(); continue
    bmesh.ops.split(bm, geom=wf)
    wf = [f for f in bm.faces if f.material_index in idx]
    vs = {v for f in wf for v in f.verts}
    for v in vs:
        g = M @ v.co; g.z = -0.16; v.co = Mi @ g
    for f in wf:
        for e in f.edges:
            if len([x for x in e.link_faces if x.material_index in idx]) == 1:
                a, b = M @ e.verts[0].co, M @ e.verts[1].co
                s, t = to_st((a.x + b.x) / 2, (a.y + b.y) / 2)
                if t < bank_hi(s) + 18: continue            # open to the river
                q = [wall_bm.verts.new((a.x, a.y, -0.4)), wall_bm.verts.new((b.x, b.y, -0.4)), wall_bm.verts.new((b.x, b.y, Z + 0.15)), wall_bm.verts.new((a.x, a.y, Z + 0.15))]
                wall_bm.faces.new(q)
    bm.to_mesh(o.data); bm.free()
wm = bpy.data.meshes.new('lagoon_wall'); wall_bm.to_mesh(wm); wall_bm.free()
wm.materials.append(bpy.data.materials['qirgoq_beton'])
wo = bpy.data.objects.new('lagoon_wall', wm); col.objects.link(wo)
# v2 facades and roads dressed in V14's own materials (tile ~9 m), so the outer quarters read as the same design
MAP = {'fasad_premium_oq': ('Housing', 9.3), 'fasad_oq': ('Housing', 9.3), 'fasad_premium_kulrang': ('Smoke', 9.69),
       'fasad_grafit': ('Smoke', 9.69), 'fasad_premium_qaymoq': ('Champagne', 8.21), 'fasad_qaymoq': ('Champagne', 8.21),
       'fasad_bej': ('Champagne', 8.21), 'fasad_jigarrang': ('Navy', 7.12), 'fasad_terrakota': ('Navy', 7.12),
       'oyna_moviy': ('Ice', 9.08), 'oyna_kumush': ('Smoke', 9.69), 'fasad_maktab': ('Ice', 9.08), 'fasad_bogcha': ('Ice', 9.08),
       'yol2': ('Asphalt', 5.12), 'yol4': ('Asphalt', 5.12), 'yol6': ('Asphalt', 5.12), 'yol_halqa': ('Asphalt', 5.12),
       'trotuar': ('Paving', 4.6), 'maysa': ('Lawn', 4.2)}
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.name in MAP and o.data.users == 1]:
    nm, k = MAP[o.name]
    m = bpy.data.materials.get(nm)
    if not m: continue
    o.data.materials[0] = m
    for l in o.data.uv_layers.active.data: l.uv = l.uv / k
exec(open('/home/user/sc/tiles.py').read())
exec(open('/home/user/sc/bridge_real.py').read())
bpy.ops.wm.save_as_mainfile(filepath='/home/user/sc/shirin_v3.blend')
print('SAVED')
