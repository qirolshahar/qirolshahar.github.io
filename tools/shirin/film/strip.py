# of the older model only the bridge, the river and its banks stay
import sys; sys.path.insert(0, __file__.rsplit('/', 1)[0])
from glb import *
D=sys.argv[2]+'/' if len(sys.argv)>2 else '/home/user/oyin/godot/models/shirin/'; KEEP=('qirgoq_beton','beton_och','po','shagal','metall','chiroq','qum','yol','suv','asfalt','beton','chiziq','tros','kabel')
for f in('shirin.glb','shirin_far.glb'):
    j,b=load(D+f); nb=[]; off=0; acc2=[]; bv=[]; used={}; out=[]; tris=0; names=set(); drop=set()
    def cp(i):
        global off
        a=dict(j['accessors'][i]); q=acc(j,b,i); d=q.tobytes(); d+=b'\0'*(-len(d)%4); bv.append(dict(buffer=0,byteOffset=off,byteLength=len(d))); nb.append(d); off+=len(d); a['bufferView']=len(bv)-1; a.pop('byteOffset',None); acc2.append(a); return len(acc2)-1
    for n in j['nodes']:
        if 'mesh' not in n: continue
        ps=[]
        for p in j['meshes'][n['mesh']]['primitives']:
            nm=j['materials'][p['material']]['name']; base=nm.split('.')[0]
            q=acc(j,b,p['attributes']['POSITION'])
            deck_=base in('Asphalt','trotuar_qizil','Paving','Limestone','Steel','Graphite')
            if not base.startswith(KEEP) and not deck_: drop.add(base); continue
            if deck_:
                import math
                ix=acc(j,b,p['indices']).ravel().astype(np.int64).reshape(-1,3); m_=q[ix].mean(1); DB=np.array([180.,700.])/math.hypot(180,700); NB=np.array([DB[1],-DB[0]]); O=np.array([(67.01045-66.966)*85707.86-342.8,-6769.3-((39.653-39.70178)*110990+52.)]); e=np.c_[m_[:,0],-m_[:,2]]-O; ok=(np.abs(e@NB)<22)&(e@DB<560)&(e@DB>-420); ix=ix[ok]
                if not len(ix): continue
                j['accessors'].append(dict(j['accessors'][p['indices']],count=len(ix)*3)); np_=ix.astype(CT[j['accessors'][p['indices']]['componentType']]).tobytes(); np_+=b'\0'*(-len(np_)%4); j['bufferViews'].append(dict(buffer=0,byteOffset=len(b),byteLength=len(np_))); b=b+np_; j['accessors'][-1].update(bufferView=len(j['bufferViews'])-1,byteOffset=0); p=dict(p,indices=len(j['accessors'])-1)
            if base.startswith(('qirgoq_beton','shagal','qum','po')):
                import math
                ix=acc(j,b,p['indices']).ravel().astype(np.int64).reshape(-1,3); m_=q[ix].mean(1); DB=np.array([180.,700.])/math.hypot(180,700); NB=np.array([DB[1],-DB[0]]); O=np.array([(67.01045-66.966)*85707.86-342.8,-6769.3-((39.653-39.70178)*110990+52.)]); e=np.c_[m_[:,0],-m_[:,2]]-O; u=e@NB+900; v=e@DB-250; bk=np.interp(u,[-560,-420,-300,-50,420,560],[95,80,38,0,0,2]); no=(u>-600)&(u<1740)&(v>(bk+3 if base!='po' else 60))&(v<1300)
                if no.any():
                    ix=ix[~no]
                    if not len(ix): continue
                    j['accessors'].append(dict(j['accessors'][p['indices']],count=len(ix)*3)); np_=ix.astype(CT[j['accessors'][p['indices']]['componentType']]).tobytes(); np_+=b'\0'*(-len(np_)%4); j['bufferViews'].append(dict(buffer=0,byteOffset=len(b),byteLength=len(np_))); b=b+np_; j['accessors'][-1].update(bufferView=len(j['bufferViews'])-1,byteOffset=0); p=dict(p,indices=len(j['accessors'])-1)
            names.add(nm); tris+=j['accessors'][p['indices']]['count']//3; ps.append(dict(attributes={k:cp(v) for k,v in p['attributes'].items()},indices=cp(p['indices']),material=p['material']))
        if ps: out.append(dict(name=n['name'],primitives=ps))
    print(f,'kept',sorted(names),'triangles',tris); print('dropped',sorted(drop)[:80])
    k={x:j[x] for x in j if x not in('nodes','meshes','accessors','bufferViews','buffers','scenes','scene')}
    um=sorted({p['material'] for m in out for p in m['primitives']}); mm={o:i for i,o in enumerate(um)}
    for m in out:
        for p in m['primitives']: p['material']=mm[p['material']]
    k['materials']=[j['materials'][o] for o in um]; tx=[]
    def walk(d):
        if isinstance(d,dict):
            for a,v in d.items():
                if a.endswith('Texture') and isinstance(v,dict) and 'index' in v:
                    if v['index'] not in tx: tx.append(v['index'])
                    v['index']=tx.index(v['index'])
                walk(v)
        elif isinstance(d,list): [walk(v) for v in d]
    walk(k['materials']); k['textures']=[dict(j['textures'][t]) for t in tx]; im_=[]
    for t in k['textures']:
        if t['source'] not in im_: im_.append(t['source'])
        t['source']=im_.index(t['source'])
    k['images']=[dict(j['images'][q]) for q in im_]
    for a in('textures','images'):
        if not k[a]: k.pop(a)
    print('pictures',[q.get('name') for q in k.get('images',[])])
    # pictures inside the file
    for im in k.get('images',[]):
        if 'bufferView' in im: v=j['bufferViews'][im['bufferView']]; d=b[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]; d+=b'\0'*(-len(d)%4); bv.append(dict(buffer=0,byteOffset=off,byteLength=v['byteLength'])); nb.append(d); off+=len(d); im['bufferView']=len(bv)-1
    k.update(nodes=[dict(name=m['name'],mesh=i) for i,m in enumerate(out)],meshes=out,accessors=acc2,bufferViews=bv,buffers=[dict(byteLength=off)],scenes=[dict(nodes=list(range(len(out))))],scene=0)
    js=json.dumps(k,separators=(',',':')).encode(); js+=b' '*(-len(js)%4); B_=b''.join(nb)
    if len(sys.argv)>1: open(sys.argv[1]+'/'+f,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(B_))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(B_),b'BIN\0')+B_); print('written',(28+len(js)+len(B_))/1e6,'MB')
