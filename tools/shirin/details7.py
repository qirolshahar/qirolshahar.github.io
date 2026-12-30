import re
# exec'd after the quarters are placed: cars parked along the side streets (not on Shirin's ring, where the game's own
# traffic drives), in the core and in every copied quarter; a few real car models of the game, one mesh each.
CARS = ['chevrolet_cobalt_2014', 'toyota_corolla_2014', 'dacia_duster_2010']
PAINT = [('oq', (0.82, 0.82, 0.8)), ('kumush', (0.5, 0.52, 0.55)), ('qora', (0.03, 0.03, 0.035)), ('kok', (0.05, 0.1, 0.26)),
         ('qizil', (0.45, 0.03, 0.03)), ('oq2', (0.86, 0.85, 0.82)), ('kulrang', (0.24, 0.25, 0.27))]
m_glass = mat('mashina_oyna', (0.02, 0.025, 0.03), 0.05, 0.3); m_tyre = mat('mashina_shina', (0.03, 0.03, 0.03), 0.9)
m_trim = mat('mashina_plastik', (0.06, 0.06, 0.065), 0.6); m_red = mat('mashina_stop', (0.6, 0.02, 0.02), 0.3)
m_head = mat('mashina_fara', (0.75, 0.78, 0.8), 0.1, 0.5); m_rim = mat('mashina_disk', (0.55, 0.56, 0.58), 0.3, 0.9)
INNER = ('seat', 'dash', 'carpet', 'belt', 'steer', 'speaker', 'screen', 'leather', 'fabric', 'Material.0', 'misc')
def car_mat(nm, paint):
    nm = re.sub(r'\.\d+$', '', nm); l = nm.lower()
    if 'glass' in l and 'lens' not in l or 'window' in l: return m_glass
    if 'lamp_red' in l: return m_red
    if 'lamp' in l or 'lens' in l: return m_head
    if 'tread' in l or 'tyre' in l or 'tire' in l: return m_tyre
    if 'rim' in l or 'wheel' in l: return m_rim
    if nm == 'Body' or nm.startswith('Skin'): return paint
    return m_trim
pcar = []
for nm in CARS:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath='/home/claude/qirolshahar.github.io/godot/models/vehicles/%s.glb' % nm)
    new_ = [o for o in bpy.data.objects if o not in before]
    bmc = bmesh.new(); names = []
    for o in [o for o in new_ if o.type == 'MESH']:
        b = bmesh.new(); b.from_mesh(o.data); b.transform(o.matrix_world)
        mn_ = [m.name if m else '' for m in o.data.materials]
        drop = [f for f in b.faces if f.material_index < len(mn_) and any(k.lower() in mn_[f.material_index].lower() for k in INNER) and 'glass' not in mn_[f.material_index].lower()]
        bmesh.ops.delete(b, geom=drop, context='FACES')
        for f in b.faces:
            k = mn_[f.material_index] if f.material_index < len(mn_) else ''
            if k not in names: names.append(k)
            f.material_index = names.index(k)
        tmp = bpy.data.meshes.new('t')
        for _ in range(40): tmp.materials.append(None)
        b.to_mesh(tmp); b.free(); bmc.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    for o in new_: bpy.data.objects.remove(o)
    vs = np.array([v.co[:] for v in bmc.verts]); mn, mx = vs.min(0), vs.max(0); size = mx - mn
    rot = mathutils.Matrix.Rotation(math.pi / 2, 4, 'Z') if size[1] > size[0] else mathutils.Matrix()
    bmesh.ops.transform(bmc, matrix=mathutils.Matrix.Translation((-(mn[0] + mx[0]) / 2, -(mn[1] + mx[1]) / 2, -mn[2])), verts=bmc.verts)
    bmesh.ops.transform(bmc, matrix=rot, verts=bmc.verts)
    base = bpy.data.meshes.new('pcarb_' + nm)
    p0_ = mat('mashina_' + PAINT[0][0], PAINT[0][1], 0.25, 0.6)
    for k in names: base.materials.append(car_mat(k, p0_))
    bmc.to_mesh(base); bmc.free()
    tob = bpy.data.objects.new('tmpcar', base); bpy.context.scene.collection.objects.link(tob)
    dm = tob.modifiers.new('d', 'DECIMATE'); dm.ratio = min(1.0, 1500.0 / max(1, len(base.polygons)))
    dg = bpy.context.evaluated_depsgraph_get(); dec = bpy.data.meshes.new_from_object(tob.evaluated_get(dg))
    bpy.data.objects.remove(tob)
    for pi_, (pn, pc_) in enumerate(PAINT):
        if (pi_ + len(pcar)) % 2 and pi_ > 3: continue
        me = dec.copy(); me.name = 'pcar_%s_%s' % (nm.split('_')[0], pn);         paint = mat('mashina_' + pn, pc_, 0.25, 0.6)
        for i_, k in enumerate(names): me.materials[i_] = car_mat(k, paint)
        if not pcar: print('mi', sorted(set(p.material_index for p in me.polygons)))
        pcar.append(me)
    print('car', nm, len(dec.polygons), [round(v, 2) for v in size], names)
# the side streets: V14's crossings' vertical streets, but not the ring (x -612, 583) nor the main street (x -205)
vst = {}
for (xc, y, hw, *_ ) in XINGS:
    if abs(xc + 612) < 15 or abs(xc - 583) < 15 or abs(xc + 205) < 15: continue
    key_ = round(xc / 8)
    vst.setdefault(key_, []).append((xc, hw))
streets = [(float(np.mean([a for a, b in v])), float(np.mean([b for a, b in v]))) for v in vst.values()]
spots = []
rng_c = random.Random(3)
for (xc, hw) in streets:
    for side in (-1, 1):
        xs_ = xc + side * (hw - 1.3)
        for y in np.arange(-240.0, 197.0, 6.3):
            if any(abs(y - r) < HWA + 9 for r in Y_AVE): continue
            if not (ga(xs_, y) and ga(xs_, y + 3) and ga(xs_, y - 3)): continue
            if rng_c.random() < 0.6: continue
            spots.append((xs_, y, math.pi / 2 if side > 0 else -math.pi / 2, rng_c.randrange(len(pcar))))
# the rail avenue's and row 104's kerbs too (they are not on the ring)
for y in (-1.0, 104.0):
    for side in (-1, 1):
        for x in np.arange(-600.0, 575.0, 6.3):
            yy = y + side * (HWA - 1.3) if y > 50 else y + side * 7.8
            if any(abs(x - xc) < hw + 9 for (xc, ry, hw, *_ ) in XINGS if ry == y): continue
            if not (ga(x, yy) and ga(x + 3, yy) and ga(x - 3, yy)): continue
            if rng_c.random() < 0.65: continue
            spots.append((x, yy, 0.0 if side < 0 else math.pi, rng_c.randrange(len(pcar))))
print('parking spots', len(spots))
pcol = coll('skyline')
TOFF = []                                                   # (kind, ds, dt) of each copied quarter
for (s0, s1, t0, t1) in PLACED:
    kk = 'W' if abs((s1 - s0) - (W1 - W0)) < 1 else 'E'
    a_ = TILES[kk][0] - AX
    TOFF.append((kk, s0 - a_, t0 - T0))
def put_car(x, y, th, k, ds=0.0, dt=0.0):
    e0, n0 = off(ds, dt)
    p = T @ mathutils.Vector((x, y, AZ - 0.02))
    o = bpy.data.objects.new('pcar', pcar[k]); pcol.objects.link(o)
    o.matrix_world = mathutils.Matrix.Translation((p.x + e0, p.y + n0, p.z)) @ mathutils.Matrix.Rotation(C.ANGC + th, 4, 'Z')
ncar = 0
for (x, y, th, k) in spots:
    if inside_keep_v14(x, y): put_car(x, y, th, k); ncar += 1
    for (kk, ds, dt) in TOFF:
        if in_tile(kk, x, y): put_car(x, y, th, (k + int(ds)) % len(pcar), ds, dt); ncar += 1
print('parked cars', ncar)
