# exec'd after details6.py: V14's lawns as wooded as its renders show them: trees on the lawns between and around the
# blocks, never on a carriageway, a path or a plaza, never against a wall
lawn_g = np.zeros((300, 700), bool)                         # 2 m cells, V14's frame, like ASPH
for o in [o for o in col.objects if o.type == 'MESH' and o.data.users == 1]:
    me = o.data; ms = me.materials; M = o.matrix_world
    li = {i for i, m in enumerate(ms) if m and m.name.split('.')[0] == 'Lawn'}
    if not li: continue
    me.calc_loop_triangles()
    for tr in me.loop_triangles:
        if tr.material_index not in li or tr.area < 1.0: continue
        vs = [M @ me.vertices[i].co for i in tr.vertices]
        if max(v.z for v in vs) > Z + 1.0: continue
        a_, b_, c_ = [np.array(st_to_v14(*cst(v.x, v.y))) for v in vs]
        Q = np.array([a_, b_, c_]); x0, y0 = Q.min(0); x1, y1 = Q.max(0)
        ii = np.arange(max(int((x0 + 700) / 2), 0), min(int((x1 + 700) / 2) + 1, 700))
        jj = np.arange(max(int((y0 + 300) / 2), 0), min(int((y1 + 300) / 2) + 1, 300))
        if not len(ii) or not len(jj): continue
        I, J = np.meshgrid(ii, jj); P = np.c_[I.ravel() * 2 - 699.0, J.ravel() * 2 - 299.0]
        v0 = c_ - a_; v1 = b_ - a_; v2 = P - a_
        d00 = v0 @ v0; d01 = v0 @ v1; d11 = v1 @ v1; den = d00 * d11 - d01 * d01
        if abs(den) < 1e-9: continue
        d20 = v2 @ v0; d21 = v2 @ v1
        u = (d11 * d20 - d01 * d21) / den; w_ = (d00 * d21 - d01 * d20) / den
        inside = (u >= 0) & (w_ >= 0) & (u + w_ <= 1)
        lawn_g[J.ravel()[inside], I.ravel()[inside]] = True
print('lawn cells', int(lawn_g.sum()))
from scipy import ndimage as _nd
ok = _nd.binary_erosion(lawn_g, iterations=2)               # 4 m inside the lawn's edge
ok &= ~_nd.binary_dilation(ASPH, iterations=3)              # 6 m off any asphalt
roof2 = HR_[::2, ::2][:230, :635] > 0                         # roofs on 2 m cells, from x -650, y -250
rb = np.zeros_like(ok); rb[25:25 + roof2.shape[0], 25:25 + roof2.shape[1]] = roof2
ok &= ~_nd.binary_dilation(rb, iterations=3)                # 6 m off the walls
have = [st_to_v14(*cst(o.matrix_world.translation.x, o.matrix_world.translation.y)) for o in col.objects if o.type == 'MESH' and o.name.startswith('Chinor')]
hv = np.zeros_like(ok)
for x, y in have:
    i, j = int((x + 700) / 2), int((y + 300) / 2)
    if 0 <= i < 700 and 0 <= j < 300: hv[j, i] = True
ok &= ~_nd.binary_dilation(hv, iterations=3)
chin_ = [o for o in col.objects if o.type == 'MESH' and o.data.users > 1 and o.name.startswith('Chinor')]
rng8 = random.Random(8); n8 = 0
for j in range(0, 300, 4):
    for i in range(0, 700, 4):
        jj_, ii_ = j + rng8.randrange(4), i + rng8.randrange(4)
        if jj_ >= 300 or ii_ >= 700 or not ok[jj_, ii_] or rng8.random() < 0.3: continue
        x, y = ii_ * 2 - 700 + rng8.uniform(0, 2), jj_ * 2 - 300 + rng8.uniform(0, 2)
        src_ = chin_[n8 % len(chin_)]
        c = bpy.data.objects.new(src_.name, src_.data); col.objects.link(c)
        M = src_.matrix_world.copy(); p = T @ mathutils.Vector((x, y, 0.0)); M.translation = p
        c.matrix_world = M @ mathutils.Matrix.Rotation(rng8.uniform(0, 6.3), 4, 'Z') @ mathutils.Matrix.Scale(rng8.uniform(0.8, 1.15), 4)
        n8 += 1
print('lawn trees', n8)
