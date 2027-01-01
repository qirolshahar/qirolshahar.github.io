import json,struct,numpy as np
from scipy.spatial.transform import Rotation as Ro
def load(n):
    b=open(f'/home/user/oyin/godot/assets/people/{n}.glb','rb').read(); k=struct.unpack('<I',b[12:16])[0]; g=json.loads(b[20:20+k]); N=g['nodes']; par={c:i for i,q in enumerate(N) for c in q.get('children',[])}
    def loc(i): q=N[i]; m=np.eye(4); m[:3,:3]=Ro.from_quat(q.get('rotation',[0,0,0,1])).as_matrix()*np.array(q.get('scale',[1,1,1])); m[:3,3]=q.get('translation',[0,0,0]); return m
    def glo(i): return loc(i) if i not in par else glo(par[i])@loc(i)
    js=g['skins'][0]['joints']; o={}
    for i in js:
        m=glo(i); r=m[:3,:3]/np.linalg.norm(m[:3,:3],axis=0); p=N[par[i]]['name'] if i in par else None; o[N[i]['name']]=dict(p=m[:3,3],r=r,par=p,l=Ro.from_quat(N[i].get('rotation',[0,0,0,1])).as_matrix(),t=np.array(N[i].get('translation',[0,0,0])),s=np.linalg.norm(m[:3,:3],axis=0)[0])
    return o,g,b[28+k:]
