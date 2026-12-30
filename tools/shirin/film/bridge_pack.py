"""After bridge.py: its arrays and light pictures for the game, and the old bridge taken out of the model (only the roadway stays).
python bridge_pack.py BRIDGE.npz RAWDIR GAME_MODELS_SHIRIN"""
import sys, os, json, struct, numpy as np
from PIL import Image
q = np.load(sys.argv[1]); R, D = sys.argv[2], sys.argv[3]; os.makedirs(R, exist_ok=True)
for k in q.files:
    if q[k].dtype != np.uint8: q[k].tofile(f'{R}/{k}.bin')
for k in ('deck', 'under'):
    a = q[k]; Image.fromarray(np.dstack([a, np.zeros_like(a[..., :1])])).save(f'{D}/bridge_{k}.webp', quality=92, method=4); print(k, a.shape, os.path.getsize(f'{D}/bridge_{k}.webp') // 1024, 'KB')
S0 = np.load(os.path.dirname(os.path.abspath(__file__)) + '/bridge_line.npz')['solid_n']; f_ = np.fromfile(f'{D}/solid.dat', '<f4')[:int(S0) * 9]; np.r_[f_, q['solid'].ravel()].astype('<f4').tofile(f'{D}/solid.dat'); print('solid', len(f_) // 9, '+', len(q['solid']) // 3)
OLD = {'beton_och', 'trotuar_qizil', 'chiroq', 'poʻlat_oq', 'Paving'}; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import bridge_frame as bf, glb
for f in ('shirin.glb', 'shirin_far.glb'):
    p = f'{D}/{f}'; j, b = glb.load(p); b = bytearray(b); gone = kept = 0
    for nd in j['nodes']:
        if 'mesh' not in nd: continue
        me = j['meshes'][nd['mesh']]; pr2 = []
        for pr in me['primitives']:
            m = j['materials'][pr['material']]['name']; v = glb.acc(j, b, pr['attributes']['POSITION']).astype(float) + np.array(nd.get('translation', [0, 0, 0]), float); ai = pr['indices']; t = glb.acc(j, b, ai).reshape(-1, 3); g = bf.to_bf(v)[t].mean(1)
            if m in OLD: keep = np.zeros(len(t), bool)
            elif m in ('metall', 'qirgoq_beton'): keep = ~((np.abs(g[:, 0]) < 18.6) & (g[:, 1] > -335) & (g[:, 1] < 540)) & ~((g[:, 0] < -8) & (g[:, 1] < 236) & (m == 'qirgoq_beton'))
            elif m == 'yol6': h_ = bf.to_bf(v)[t]; keep = ~((np.abs(h_[:, :, 0]).max(1) < 11.7) & (h_[:, :, 2].max(1) > .4) & (h_[:, :, 1].min(1) > -331) & (h_[:, :, 1].max(1) < 535.6))
            else: keep = np.ones(len(t), bool)
            gone += int((~keep).sum()); kept += int(keep.sum())
            if not keep.any(): continue
            if not keep.all():
                a = j['accessors'][ai]; vw = j['bufferViews'][a['bufferView']]; o = vw.get('byteOffset', 0) + a.get('byteOffset', 0); w = t[keep].astype(glb.CT[a['componentType']]).tobytes(); b[o:o + len(w)] = w; a['count'] = int(keep.sum()) * 3; a.pop('min', None); a.pop('max', None)
            pr2.append(pr)
        if pr2: me['primitives'] = pr2
        else: nd.pop('mesh')
    used = sorted({nd['mesh'] for nd in j['nodes'] if 'mesh' in nd}); new = {o: i for i, o in enumerate(used)}; j['meshes'] = [j['meshes'][o] for o in used]
    for nd in j['nodes']:
        if 'mesh' in nd: nd['mesh'] = new[nd['mesh']]
    js = json.dumps(j, ensure_ascii=False, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); open(p, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(b)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(b), b'BIN\0') + bytes(b)); print(f, 'old pieces out', gone, 'stay', kept)
