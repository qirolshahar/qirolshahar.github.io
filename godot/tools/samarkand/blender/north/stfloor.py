# the station's plinth and steps as a floor for people: one height a metre
import json,pickle,numpy as np,embreex.rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
S='/tmp/claude-0/s/512271166213/scratchpad/sam3/'; o=pickle.load(open(S+'out/station.pkl','rb')); v=o['v'].astype(np.float32); f=o['f'][o['solid']].astype(np.int32)
p=np.array(o['plinth']['p']); x0,z0=np.floor(p.min(0)-6).astype(int); x1,z1=np.ceil(p.max(0)+6).astype(int); w,d=int(x1-x0),int(z1-z0); X,Z=np.meshgrid(x0+.5+np.arange(w),z0+.5+np.arange(d)); top=o['plinth']['y']
sc=rs.EmbreeScene(); TriangleMesh(sc,v,f); q=np.stack([X.ravel(),np.full(X.size,top+.4),Z.ravel()],1).astype(np.float32); dn=np.tile(np.array([0,-1,0],np.float32),(len(q),1)); r=sc.run(q,dn,output=True); h=np.where((r['primID']>=0)&(r['tfar']<2.6),q[:,1]-r['tfar'],-999.)
print('floor',w,d,(h>-900).mean().round(2),'heights',np.unique(h[h>-900].round(2))[:12],np.unique(h[h>-900].round(2))[-4:])
F=json.load(open(S+'gameD/bin/floor.json')); F=[a for a in F if a['name']!='station']; F.append(dict(name='station',x0=int(x0),z0=int(z0),w=w,d=d,h=[round(float(a),2) for a in h])); json.dump(F,open(S+'gameD/bin/floor.json','w'))
